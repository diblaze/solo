#!/usr/bin/env bash
# Usage: editors.sh record <base> <session|unknown>
#        editors.sh route <base> [--hard] [--failed <agent>]...
#        editors.sh verify <base> <reviewer-session> <expected-agent>
set -euo pipefail

die() { echo "editors.sh: $*" >&2; exit 2; }
op=${1:-} ref=${2:-} hard="" failed=""
dir="$(cd "$(dirname "$0")" && pwd)"
case $op in
  record|verify)
    if [[ $op == verify ]]; then
      [[ $# == 4 && -n $4 ]] || die "usage: editors.sh verify <base> <reviewer-session> <expected-agent>"
      expected=$4
    else
      [[ $# == 3 ]] || die "expected a base and session ID"
    fi
    session=$3
    [[ $session =~ ^ses_[A-Za-z0-9_-]+$ || ($op == record && $session == unknown) ]] || die "invalid session ID" ;;
  route)
    [[ $# -ge 2 ]] || die "missing base"
    shift 2
    while (( $# )); do
      case $1 in
        --hard) hard=-hard ;;
        --failed)
          [[ ${2:-} =~ ^solo/reviewer(-[a-z0-9-]+)?$ ]] || die "invalid failed reviewer"
          failed+="$2 "; shift ;;
        *) die "unknown option: $1" ;;
      esac
      shift
    done ;;
  *) die "unknown operation: $op" ;;
esac
[[ -n $ref ]] || die "missing base"
branch="$(git symbolic-ref --quiet HEAD)" || die "detached checkout"
if [[ $ref != origin/* && $ref != refs/* ]] && git show-ref --verify --quiet "refs/remotes/origin/$ref"; then
  ref="refs/remotes/origin/$ref"
fi
base="$(git rev-parse --verify --quiet --end-of-options "$ref^{commit}")" || die "unknown base: $ref"
mb="$(git merge-base "$base" HEAD)" || die "base and HEAD share no history"
top="$(git rev-parse --show-toplevel)"
cd "$top"
log="$(git rev-parse --git-common-dir)/solo-editors-$(git hash-object --stdin <<<"$branch").jsonl"
tmp="$(mktemp -d)"
replacement=""
trap 'rm -rf "$tmp"; if [[ -n $replacement ]]; then rm -f -- "$replacement"; fi' EXIT

# Snapshot the worktree, not the index. Never follow links or read denied files.
if [[ $op == record ]]; then next_mark="$(jq -n 'now * 1000 | floor')"; fi
scope=(. ':(exclude)openspec')
git diff --name-only -z "$mb" -- "${scope[@]}" >"$tmp/paths"
git ls-files -z --others --exclude-standard -- "${scope[@]}" >>"$tmp/paths"
while IFS= read -r -d '' path; do
  protected=false
  case "/$path" in
    */secrets/*|*.sops*|*/keys.txt|*/auth.json|*/.env/*|*/.env.*/*) protected=true ;;
    */.env.example|*/.env.local.example) ;;
    */.env|*/.env.*) protected=true ;;
  esac
  if $protected; then blob=""
  elif [[ -L $path ]]; then
    hash="$(readlink -n -- "$path" | git hash-object --stdin)"
    blob="link:$hash"
  elif [[ -f $path ]]; then
    blob="$(git hash-object --no-filters -- "$path")"
    if [[ -x $path ]]; then blob="exec:$blob"; fi
  elif [[ ! -e $path ]]; then blob=deleted
  else blob=""; fi
  jq -cn --arg path "$path" --arg blob "$blob" '{$path,$blob}'
done <"$tmp/paths" >"$tmp/current"

# A removed path may have been renamed and edited into any changed destination.
history=/dev/null
damaged=false
if [[ -f $log && -s $tmp/current ]]; then
  if jq -es 'all(.[]; (.mark | type == "number") or
    ((.path | type == "string") and (.blob | type == "string") and
     (.models | type == "array" and all(.[]; type == "string"))))' "$log" >/dev/null 2>&1; then
    history=$log
  else
    echo "editors.sh: invalid evidence in $log; treating edits as unknown" >&2
    damaged=true
  fi
fi
jq -cs --slurpfile current "$tmp/current" '
  def gap: any(.[]; .gap or .models == []);
  (map(select(.path)) | group_by(.path) | INDEX(.[0].path)) as $by_path
  | INDEX($current[]; .path) as $now
  | [ $by_path[][] | select($now[.path] == null or ($now[.path].blob == "deleted" and .blob != "deleted")) ] as $removed
  | ([$removed[].models[]] | unique) as $carried
  | $current | unique_by(.path)[]
  | ($by_path[.path] // []) as $prior
  | .new = ($prior[-1].blob != .blob)
  | .models = [$prior[].models[]] | .gap = ($prior | gap)
  | if .new and .blob != "deleted" then .models += $carried | .gap = (.gap or ($removed | gap)) else . end
' "$history" >"$tmp/state"

# Reduce each page before it leaves the pipe. Never store or print session text.
messages() {
  local url="/api/session/${1:-$session}/message?type=assistant" query="order=asc" cursor seen=" " page
  while :; do
    page="$(opencode api get "$url&$query" | jq -ce --arg op "${2:-$op}" --arg cursor "${cursor:-}" \
      --arg expected "${expected:-}" --argjson mark "${mark:-0}" '
      def require(ok): if ok then . else error("invalid evidence") end;
      def nonempty: type == "string" and length > 0;
      def model: .model | require((.providerID | nonempty) and (.id | nonempty)) | .providerID + "/" + .id;
      def token: nonempty and test("\\A[A-Za-z0-9_][A-Za-z0-9_.:-]*\\z");
      def millis: if type == "number" and . >= 0 then . else null end;
      def review:
        ([.content[] | select(.type == "text") | .text | require(type == "string")]
          | join("") | gsub("[`*]"; "")) as $text
        | [$text | split("\n")[] | scan("^\\s*(?:No findings\\.\\s*$|.+?:[0-9]+(?:-[0-9]+)?(?:,\\s*[0-9]+(?:-[0-9]+)?)*: (CRIT|WARN|CUT):\\s*\\S)") | .[0]] as $lines
        | require(.agent | nonempty) | {model: model, matches: (.agent == $expected),
          actual:{model:(if (.model.providerID | token) and (.model.id | split("/") |
                    all(.[]; test("\\A[A-Za-z0-9_@~][A-Za-z0-9_.:@~-]*\\z"))) then model else null end),
                  variant:(.model.variant | if token then . else null end)},
          start:((try .time.created catch null) | millis), end:((try .time.completed catch null) | millis),
          counts: [("CRIT","WARN","CUT") as $severity | $lines | map(select(. == $severity)) | length],
          valid: (.finish == "stop" and ($lines | length > 0) and
             ((.agent | startswith("solo/reviewer") | not) or ($text | test("(^|\\n)[ \\t]*Checked:\\s*\\S"))))};
      def edits:
        . as $turn | .content[] | require(.type | nonempty)
        | select(.type == "tool") | require(.name | nonempty)
        | select($op != "parent" or (.name | IN("edit","write","patch")))
        | select(.name | IN("edit","write","patch","shell","execute","subagent"))
        | select(.state.status != "running" and .state.status != "streaming")
        | require((.state.status | IN("completed","error")) and (.time.completed | type == "number"))
        | select(.time.completed >= $mark)
        | if .name == "subagent" then {child: .state.metadata.sessionID} else $turn | model end;
      require((.data | type == "array") and (.cursor | type == "object"))
      | require($op != "parent" or (.data | length > 0) or ($cursor != "" and .cursor.next == null))
      | {next: (.cursor.next | require(. == null or nonempty) | if . then @uri else "" end),
         turns: [.data[] | require(.type == "assistant" and (.content | type == "array"))
           | if $op == "verify" then review else edits end]}')" || return 1
    jq -c '.turns[]' <<<"$page" || return 1
    cursor="$(jq -r '.next' <<<"$page")" || return 1
    [[ -n $cursor ]] || break
    [[ $seen != *" $cursor "* ]] || return 1
    seen+="$cursor "
    query="cursor=$cursor"
  done
}

parent=${OPENCODE_SESSION_ID:-}
models='[]' gap=true
if [[ $op == record && $session != unknown && $damaged == false ]] && jq -es 'any(.[]; .new and .blob != "")' "$tmp/state" >/dev/null; then
  mark="$(jq -s 'last.mark // 0' "$history")"
  if ! models="$(messages 2>/dev/null | jq -cs unique)"; then
    echo "editors.sh: unknown editor: session evidence unavailable or incomplete" >&2
    models='[]'
  elif jq -e 'any(.[]; type == "object")' <<<"$models" >/dev/null; then
    echo "editors.sh: unknown editor: unrecorded child dispatch since last record" >&2
    models='[]'
  elif [[ $models == '[]' ]]; then
    echo "editors.sh: unknown editor: no finished edit-capable call since last record" >&2
  else gap=false; fi
  # Count concurrent parent writes, not its dispatch and housekeeping commands.
  if [[ -n $parent && $parent != "$session" ]]; then
    if [[ $parent =~ ^ses_[A-Za-z0-9_-]+$ ]] && inline="$(messages "$parent" parent 2>/dev/null | jq -cs unique)"; then
      models="$(jq -c --argjson inline "$inline" '. + $inline | unique' <<<"$models")"
    else
      echo "editors.sh: unknown editor: parent session evidence unavailable or incomplete" >&2
      gap=true
    fi
  fi
fi
if [[ $op == record ]]; then
  jq -c --argjson models "$models" --argjson gap "$gap" '
    if .new and .blob != "" then .models = (.models + $models | unique) | .gap = (.gap or $gap) else . end
    | del(.new)
  ' "$tmp/state" >"$tmp/record"
  if ! $damaged; then
    replacement="$(mktemp "$log.XXXXXX")"
    jq -c 'select(.blob != "")' "$tmp/record" >"$replacement"
    jq -cn --argjson mark "$next_mark" '{$mark}' >>"$replacement"
    mv -f -- "$replacement" "$log"
    replacement=""
  fi
  jq -cs '
    {models: ([.[].models[]] | unique), unknown: [.[] | select(.gap or .blob == "") | .path]}
    | if .unknown == [] then del(.unknown) else . end
    | if .models == [] and .unknown == null then .reason = "no counted edits" else . end
  ' "$tmp/record"
  exit
fi

cfg="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
aliases=/dev/null
[[ ! -f $cfg/solo-models ]] || aliases="$cfg/solo-models"
# Explicit family.tier mappings win, regardless of variant or tier.
family='
  def family:
    . as $id | [$aliases | split("\n")[] | [scan("\\S+")]
      | select(.[0] and (.[0] | test("^(claude|gpt)\\.[^.]+$")) and .[1] and (.[1] | split("#")[0] == $id))
      | .[0] | split(".")[0]] | unique
    | if length == 1 then .[0] elif length > 1 then "unknown"
      else ($id | sub("^[^/]*/"; "") | if contains("claude") then "claude"
            elif contains("gpt") then "gpt" else "unknown" end) end;
'
jq -cs --rawfile aliases "$aliases" "$family"'
  {editors: ([.[].models[]] | unique | map({model: ., family: family})),
   unknown: [.[] | select(.new or .gap or .blob == "" or any(.models[]; family == "unknown")) | .path]}
  | .editorFamilies = ([.editors[].family] | unique - ["unknown"])
  | .gap = (.unknown != [] or .editorFamilies == [])
  | if .editors == [] and .unknown == [] then .reason = "no counted edits" else . end
' "$tmp/state" >"$tmp/editors"

if [[ $op == route ]]; then
  bash "$dir/../../plan/scripts/routes.sh" list reviewer >"$tmp/routes"
  # Read only the installed description, not a family inferred from the agent name.
  for suffix in "" -claude -gpt; do
    agent="solo/reviewer$suffix$hard"
    file="$cfg/agents/$agent.md"
    [[ -f $file ]] || continue
    description="$(sed -n '/^description: /{p;q;}' "$file")"
    model="" fam=unknown
    if [[ $description =~ Runs\ on\ ([^,\ ]+)(,\ (claude|gpt)\ family)?\.$ ]]; then
      model=${BASH_REMATCH[1]} fam=${BASH_REMATCH[3]:-unknown}
    fi
    jq -cn --arg agent "$agent" --arg model "$model" --arg family "$fam" '{$agent,$model,$family}'
  done >"$tmp/agents"
  jq -c --slurpfile agents "$tmp/agents" --slurpfile routes "$tmp/routes" \
    --arg hard "$hard" --arg failed "$failed" --rawfile aliases "$aliases" '
    (if $hard == "" then "normal" else "hard" end) as $context
    | [$routes[] | select(.context == $context)] as $prefs
    | INDEX(($routes[], $agents[]) | select(.agent); .agent) as $installed
    | [$failed | scan("\\S+") | $installed[.].model // ""] as $blocked
    | def available: .model as $model | .agent and ($blocked == [] or
        ($model != "" and all($blocked[]; . != "" and . != $model)));
      (first($aliases | split("\n")[] | [scan("\\S+")]
        | select(.[0] == "fable" and .[1]) | .[1] | split("#")[0]) // null) as $fable
    | $installed["solo/reviewer" + $hard] as $default
    | (.editorFamilies | map(if . == "claude" then "gpt" else "claude" end)) as $want
    | .candidates = ([(if $want == [] then [""] else $want end)[] as $f
       | first((($prefs | to_entries[] | select(.value.family == $f) | .value + {position:(.key + 1)}),
                $installed["solo/reviewer-" + $f + $hard], $default) | select(available))
       | if $prefs != [] then .context = $context
           | .skipped = [$prefs[:(if .position then .position - 1 else null end)][].model] else . end]
      | sort_by(.position == null) | unique_by(if .model == "" then .agent else .model end))
    | .reviewers = [.candidates[].agent]
    | .consent = [.candidates[] | select(.ask or .model == $fable or (.model | test("fable"; "i"))) | .agent]
    | [.candidates[].family] as $got
    | .missing = ($want - $got)
    | .overlap = (.editorFamilies - (.editorFamilies - $got))
    | .ask = (.consent != [] or .gap or .overlap != [] or ($got | index("unknown") != null) or .missing != [])
    | if .reviewers == [] then .status = "no review ran" | .reason = ([.reason // empty, "no distinct installed reviewer"] | join("; "))
      else . end
  ' "$tmp/editors"
  exit
fi

session_model=""
if [[ $parent =~ ^ses_[A-Za-z0-9_-]+$ ]]; then
  session_model="$(opencode api get "/api/session/$parent" 2>/dev/null |
    jq -er --arg parent "$parent" '.data | select(.id == $parent) | .model | .providerID + "/" + .id' 2>/dev/null)" || session_model=""
fi
result="not independent"
review='{}'
if ! info="$(opencode api get "/api/session/$session" 2>/dev/null |
  jq -ce --arg id "$session" '.data | select(.id == $id and has("outcome")) | {parentID,outcome,
    agent:(.agent | if type == "string" and test("\\Asolo/reviewer(-[a-z0-9-]+)?\\z") then . else "" end)}' 2>/dev/null)"; then
  reason="reviewer session unavailable"
elif ! jq -e --arg parent "$parent" '.parentID == $parent and $parent != ""' <<<"$info" >/dev/null; then
  reason="reviewer is not a child of this session"
elif ! jq -e '.outcome == "succeeded"' <<<"$info" >/dev/null; then
  result="no review ran" reason="reviewer did not succeed"
elif ! review="$(messages 2>/dev/null | jq -cs '{models: ([.[].model] | unique), matches: all(.[]; .matches),
  valid: last.valid, counts: last.counts, actual: (map(.actual) | unique), start: first.start, end: last.end}')"; then
  review='{}' reason="reviewer turns unavailable or incomplete"
elif ! jq -e '.matches' <<<"$review" >/dev/null; then
  result="no review ran" reason="reviewer agent differs from expected agent"
elif ! jq -e '.valid' <<<"$review" >/dev/null; then
  result="no review ran" reason="missing or incomplete final review"
else
  result="independent" reason="verified child and distinct families"
  if IFS=$'\t' read -r crit warn cut editor < <(jq -r --argjson review "$review" --slurpfile state "$tmp/state" '
    (if (.editors | length) > 1 then "mixed"
     elif (.editors | length) == 1 and all($state[]; (.new or .gap or .blob == "") | not) then .editors[0].model
     else "unknown" end) as $editor
    | ($review.counts + [$editor]) | @tsv' "$tmp/editors" 2>/dev/null); then
    jq -c '{actual:.actual[], start, end}' <<<"$review" |
      bash "$dir/../../plan/scripts/outcomes.sh" review "$session" "$crit" "$warn" "$cut" "$editor" "$(jq -r .agent <<<"$info")" || :
  else
    echo "editors.sh: could not prepare review outcome" >&2
  fi
fi
jq -c --rawfile aliases "$aliases" --argjson review "$review" --arg session "$session_model" \
  --arg status "$result" --arg reason "$reason" "$family"'
  .sessionFamily = ($session | family)
  | .models = ($review.models // []) | .families = (.models | map(family) | unique)
  | .overlap = (.editorFamilies - (.editorFamilies - .families))
  | .status = $status
  | if .status != "independent" then .reason = $reason
    elif .overlap != [] then .status = "not independent" | .reason = ("shared family: " + (.overlap | join(", ")))
    elif .reason == "no counted edits" then .status = "not independent"
    elif .gap or (.families | index("unknown")) then .status = "not independent" | .reason = "unknown editor or reviewer family"
    else .reason = $reason end
' "$tmp/editors"
