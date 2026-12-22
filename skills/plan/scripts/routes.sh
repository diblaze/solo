#!/usr/bin/env bash
# Read-only OpenCode preferences. A missing agent stays visible in list as agent:null.
set -euo pipefail
die() { echo "routes.sh: $*" >&2; exit 2; }
op=${1:-} role=${2:-} level="" label="" use="" skip="" failed=""
[[ $role =~ ^(planner|explorer|implementer|reviewer)$ ]] || die "unknown role: $role"
shift 2
if [[ $op == pick ]]; then
  [[ $role != reviewer ]] || die "use editors.sh route for reviewers"
  level=${1:-}
  [[ $level =~ ^(light|normal|hard|heavy)$ ]] || die "invalid level: $level"
  shift
  while (($#)); do
    [[ -n ${2:-} && $2 != --* ]] || die "missing value for $1"
    case $1 in
      --label) [[ -z $label && $2 =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid label: $2"; label=$2 ;;
      --use) [[ -z $use && $2 != *[[:space:]]* ]] || die "invalid --use"; use=$2 ;;
      --skip|--failed)
        [[ $2 =~ ^solo/$role(-[a-z0-9-]+)?$ ]] || die "invalid agent: $2"
        if [[ $1 == --skip ]]; then skip+="$2 "; else failed+="$2 "; fi ;;
      *) die "unknown option: $1" ;;
    esac
    shift 2
  done
  [[ -z $use || -z $skip$failed ]] || die "--use conflicts with --skip or --failed"
elif [[ $op != list || $# != 0 ]]; then
  die "expected list <role> or pick <role> <level> [--label label] [--use id | --skip agent ... --failed agent ...]"
fi

cfg="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
models="$cfg/solo-models"
[[ -f $models ]] || models=/dev/null

# Trust only the installed role files. Read the actual pin and the family in
# the installer description, never an ID guessed from a route or file name.
installed() {
  local entry file
  [[ -f $cfg/skills/.solo ]] || return 0
  while IFS= read -r entry; do
    [[ $entry =~ ^solo/$role(-[a-z0-9-]+)?\.md$ ]] || continue
    file="$cfg/agents/$entry"
    [[ -f $file && ! -L $file ]] || continue
    awk -v agent="${entry%.md}" '
      NR == 1 {if ($0 != "---") exit; next}
      /^description: / {desc = $0}
      /^mode: subagent$/ {subagent = 1}
      /^model: / {if (NF != 2) exit; pin = $2; count++}
      /^---$/ {
        split(pin, parts, "#")
        if (!subagent || count != 1 || pin !~ /^[^/#]+\/[^#]+(#[A-Za-z0-9_-]+)?$/ || parts[2] == "default") exit
        family = "unknown"
        if (desc ~ /, claude family\.$/) family = "claude"
        if (desc ~ /, gpt family\.$/) family = "gpt"
        suffix = " Runs on " parts[1] (family == "unknown" ? "" : ", " family " family") "."
        if (substr(desc, length(desc)-length(suffix)+1) == suffix)
          print agent "\t" pin "\t" family
        exit
      }' "$file"
  done <"$cfg/skills/.solo"
}

installed | jq -Rsc --rawfile config "$models" --arg op "$op" --arg role "$role" \
  --arg level "$level" --arg task "$label" --arg use "$use" --arg skip "$skip" --arg failed "$failed" '
  def bad: "routes.sh: \(.)\n" | halt_error(2);
  def model: split("#")[0];
  def preference:
    . as $line | [scan("[^ \t]+")] | select(.[0] == "route")
    | if (length == 4 or (length == 5 and .[4] == "ask"))
         and (.[1] | test("^(planner|explorer|implementer|reviewer)$"))
         and (.[2] | test("^[a-z][a-z0-9-]*$"))
         and (.[1] != "reviewer" or (.[2] | test("^(normal|hard)$")))
         and (.[3] | test("^[^/#]+/[^#]+#[A-Za-z0-9_-]+$"))
      then select(.[1] == $role) | {context:.[2], pin:(.[3] | rtrimstr("#default")), marked:(.[4] == "ask")}
      else "malformed route: \($line)" | bad end;
  ($config | split("\n")) as $lines
  | [$lines[] | [scan("[^ \t]+")] | select(length >= 2)] as $mappings
  | (first($mappings[] | select(.[0] == "fable") | .[1] | model) // "") as $fable
  | [split("\n")[] | select(length > 0) | split("\t")
     | {agent:.[0], pin:.[1], family:.[2], model:(.[1] | model), context:$level}
     # Reused tier agents may have aliases on other tiers. Review trusts only the description.
     | .model as $id
     | ([$mappings[] | select((.[0] | test("^(claude|gpt)\\.[^.]+$")) and (.[1] | model) == $id)
        | .[0] | split(".")[0]] | unique) as $aliases
     | if $role != "reviewer" and $aliases != [] then
         .family = (if ($aliases|length) == 1 then $aliases[0] else "unknown" end)
       else . end] | sort_by(.agent) as $agents
  | [foreach ($lines[] | preference) as $r ({}; .[$r.context] += 1; $r + {position:.[$r.context]})
     | . as $p
     | (first($agents[] | select(.pin == $p.pin)) // {agent:null, family:"unknown", model:($p.pin | model)}) + $p] as $routes
  | def guarded: .marked == true or .model == $fable or (.model | test("fable";"i"));
    if $op == "list" then $routes[] | {agent,model,family,context,ask:guarded}
    else
      ($failed | [scan("\\S+")]) as $failures
      | [$skip | scan("\\S+") as $id | first($agents[] | select(.agent == $id) | .model)
         // ("unknown skipped agent: \($id)" | bad)] as $unavailable
      | ["light","normal","hard","heavy"] as $levels
      | (if ($failures|length) >= 2 then []
         elif $failures != [] then $levels[($levels | index($level)) + 1:]
         else [$task | select(. != "" and . != $level)] + [$level] end) as $contexts
      | [$contexts[] as $c | $routes[] | select(.context == $c)] as $preferred
      | (if $use == "" then $preferred
         else [$preferred[], ($routes[] | select(.context as $c | $contexts | index($c) == null)), $agents[]
           | select(.agent == $use or .model == $use
           or (($use == "claude" or $use == "gpt") and .family == $use))] end) as $choices
      | (if $use == "" then "" else "override \($use): " end) as $prefix
      | reduce $choices[] as $p
          ({agent:null, model:null, family:null, context:$level, ask:false, skipped:[],
            reason:($prefix + (if ($failures|length) >= 2 then "second failed check"
              elif $failures != [] then "no higher preference"
              elif $choices == [] then "no matching route" else "no eligible preference" end))};
           if .agent then .
             elif $p.agent == null then .skipped += ["\($p.pin) not installed"]
             elif ($unavailable | index($p.model)) then .skipped += ["\($p.model) unavailable or declined"]
             elif ($failures | index($p.agent)) then .skipped += ["\($p.model) failed check"]
             else . + ($p | {agent,model,family,context,
               ask:(guarded and (.marked or ($use | test("fable";"i") | not))),
               reason:($prefix + .context + (if .position then " preference \(.position)" else " installed agent" end))})
              end)
      | if $task != "" and all($routes[]; .context != $task) then .reason += "; no route for label \($task)" else . end
      | if .skipped != [] then .reason += "; skipped " + (.skipped | join(", ")) else . end
    end'
