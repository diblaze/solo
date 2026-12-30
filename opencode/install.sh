#!/usr/bin/env bash
# Installs solo into OpenCode V2 from this clone. Rerun to update.
# Usage: bash opencode/install.sh
#
# Writes under ${XDG_CONFIG_HOME:-$HOME/.config}/opencode, and nothing else there:
#   skills/solo-<name>/   every skill, its text adapted to OpenCode
#   agents/solo/<id>.md   one subagent per role, plus its raised (-hard) and extra-tier copies, and
#                         for a cross-family role one copy per family (-claude, -gpt) and their -hard
#   plugins/solo-*.js     the plugins in opencode/plugins/ (the commit guard)
# skills/.solo lists what it wrote: an entry the clone no longer has is deleted, a solo-named path it
# did not write is refused, and nothing else is touched.
# Models: solo-models in that directory, one "<tier> <provider/model>[#<variant>]" line per tier (haiku,
# sonnet, opus, fable). An unmapped tier takes the newest claude-<tier>-<n> model `opencode models`
# lists, when exactly one provider lists it. A region from SOLO_REGION or a "region <prefix>" line keeps
# only the models whose ID starts with "<prefix>." before the newest is picked, and refuses when none
# does; without one, region variants of the newest model are refused. A provider whose IDs all start
# with claude- ignores the region. A role's own tier is required; an extra tier without a model, or whose
# pick is refused, is skipped with the reason.
# A family copy takes a "<family>.<tier>" line, else the tier's model when it is that family, else for
# claude the catalog pick, by the same region rule; a family without a model, or on the role's own model,
# is skipped. Each description ends with the agent's model and family. An agent's variant is the one its
# line pins, else its effort; "#default" pins none, so the model runs on its default. A model that lacks
# an effort's variant either pins one or gets it defined in opencode.jsonc
# (providers.<id>.models.<model>.variants, see the README). Nothing is swapped in before all resolve,
# and the manifest owns every path before the swap writes it.
set -euo pipefail
( mapfile -d '' -t _p </dev/null && declare -A _a ) 2>/dev/null || { echo "install.sh: needs Bash 4.4 or newer (mapfile -d, declare -A), this is ${BASH_VERSION}" >&2; exit 127; }
command -v jq >/dev/null 2>&1 || echo "install.sh: warning: jq is not on PATH; solo's scripts and its commit guard need it" >&2

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
skills="$cfg/skills" models="$cfg/solo-models"
die() { echo "install.sh: $*" >&2; exit 1; }
# A manifest that is a directory, a dangling link or not a regular file would take writes it cannot hold.
if [ -e "$skills/.solo" ] || [ -L "$skills/.solo" ]; then
  [ -f "$skills/.solo" ] || die "$skills/.solo is not a regular file: move it away and rerun"
fi

mkdir -p "$skills" "$cfg/agents"
tmp="$(mktemp -d "$cfg/.solo-install.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/skills" "$tmp/agents"
catalog="$(opencode models 2>/dev/null || true)"

# fm <file> <key>: a frontmatter value; body <file>: the lines after the frontmatter.
fm() { awk -v k="$2:" 'NR == 1 && /^---$/ {f = 1; next} f && /^---$/ {exit} f && $1 == k {sub(/^[^:]*:[[:space:]]*/, ""); print; exit}' "$1"; }
body() { awk 'c >= 2 {print} /^---$/ && c < 2 {c++}' "$1"; }

# adapt [skill]: Claude Code names in skill or agent text, rewritten to OpenCode's tools and IDs.
adapt() {
  local s="${1:-}" d
  # Script paths are single-quoted, so a config path with a space stays one argument.
  d="$(printf '%s' "$skills" | sed "s/'/'\\\\''/g; s/[\\|&]/\\\\&/g")"
  sed -E \
    -e 's|(`\$\{CLAUDE_SKILL_DIR\}/\.\./\.\./agents/)planner\.md`|\1solo/planner.md`|g' \
    -e "s|\\\$\\{CLAUDE_SKILL_DIR\\}/\\.\\./([a-z0-9-]+)/([A-Za-z0-9_./-]*)|'$d/solo-\\1/\\2'|g" \
    -e "s|\\\$\\{CLAUDE_SKILL_DIR\\}/([A-Za-z0-9_./-]*)|'$d/solo-$s/\\1'|g" \
    -e 's|^!`(.*)`$|First run `\1` and read its output.|' \
    -e 's|Gate: (AskUserQuestion .* approve / revise / drop); the dialog hides chat, .* carries the plan: (.*) Question rejected for its preview → print the summary in chat and ask again with the change path|Gate: Print the plan in chat: \2 Then use \1. Put the change path|' \
    -e 's|then ask again with a fresh preview|then print the revised plan in chat and ask again|' \
    -e "s|the summary in the approve option's preview|the summary in chat before the question|" \
    -e 's|One AskUserQuestion round|One round of the question tool|g' \
    -e 's|AskUserQuestion|the question tool|g' \
    -e "s|via SendMessage|through the subagent tool with the planner's sessionID|g" \
    -e "s|one SendMessage to the planner|one subagent tool call with the planner's sessionID|g" \
    -e "s|SendMessage|the subagent tool with that child's sessionID|g" \
    -e "s|\`\\\$ARGUMENTS\`|the request's arguments|g" \
    -e "s|\\\$ARGUMENTS|the request's arguments|g" \
    -e 's|/solo:([a-z-]+)|@solo-\1|g' \
    -e 's#solo:(planner|explorer|implementer|reviewer)([^a-z-]|$)#solo/\1\2#g' \
    -e 's|solo:([a-z-]+)|solo-\1|g' \
    -e 's|, on sonnet by default and opus when dispatched with that override||' \
    -e 's|`model: "opus", effort: "high"`|`solo/implementer-opus`|' \
    -e 's|`effort: "high"`|`solo/implementer-hard`|' \
    -e 's|; in OpenCode those raises are the agents `solo/implementer-hard` and `solo/implementer-opus`||' \
    -e 's|`solo/implementer` with `model: "fable"` \(in OpenCode the agent `solo/implementer-fable`\)|`solo/implementer-fable`|' \
    -e 's|`solo/planner` once, `model: "fable"`|`solo/planner` once, or `solo/planner-fable`|' \
    -e 's|dispatch with `effort: "xhigh"`|dispatch the named reviewer or follow the `--hard` route below (`solo/reviewer-hard` is the default fallback)|' \
    -e 's|, and Claude Code never swaps||' \
    -e 's| \(also Claude Code\)||' \
    -e 's|^Any of (`CLAUDE\.md`, `\.claude/CLAUDE\.md`), (`CLAUDE\.local\.md`) at the root .*|Leave \1 and \2 alone at the root and in mapped subdirectories. In the approval question, name each `CLAUDE.md` path where a new `AGENTS.md` in the same directory would take precedence and prevent automatic loading.|' \
    -e 's|the `CLAUDE\.md` loading note if it applies,|each `CLAUDE.md` path no longer loaded automatically because the new `AGENTS.md` takes precedence, and|' \
    -e 's|, and `claude plugin validate --strict` fails||' \
    -e 's|; in a plugin repo also `claude plugin validate --strict \.`\. Both must pass\.|. It must pass.|' \
    -e '/^[[:space:]]*- Claude Code: failed verification/d' \
    -e 's|Everything detectable is stated, not asked\.|& If the root has `CLAUDE.md` but no `AGENTS.md`, warn that the new file will take precedence and stop OpenCode from loading `CLAUDE.md` automatically. Leave `CLAUDE.md` unchanged.|' \
    -e 's|Claude Code loads|OpenCode loads|'
}

# mapped <key>: m = the models file's model for that key, or empty.
mapped() {
  m=""
  [ ! -f "$models" ] || m="$(awk -v k="$1" '$1 == k {print $2; exit}' "$models")"
  [ -z "$m" ] || [[ "$m" =~ ^[^/#]+/[^#]+(#[A-Za-z0-9_-]+)?$ ]] || die "$models: $1 $m: want <provider/model> or <provider/model>#<variant>"
  [ -z "$m" ] || echo "$1: $m (from $models)"
}

# no <optional> <message>: dies, or for an optional pick prints the message; the caller then returns.
no() { [ -n "$1" ] || die "$2"; echo "$2"; }

# picked <tier> [optional] [label]: m = the newest catalog model of that tier, or empty; refuses one at
# several providers, none in the named region, or several regions without one named. An optional pick
# prints why instead. The label names the models file line, the tier by default.
picked() {
  local c n r all
  # Version-sorted on the part from claude-<tier>-, so a region prefix does not decide which is newest.
  c="$(awk -v t="$1" '{i = index($0, "/"); m = substr($0, i + 1)}
    i > 1 && match(m, "(^|[^a-z0-9])claude-" t "-[0-9]") {k = substr(m, RSTART); sub(/^[^a-z0-9]/, "", k); print k "\t" $0}' <<<"$catalog" | sort -u | sort -t$'\t' -k1,1V)"
  m=""
  [ -n "$c" ] || return 0
  n="$(cut -f2 <<<"$c" | cut -d/ -f1 | sort -u | wc -l)"
  [ "$n" -eq 1 ] || { no "${2:-}" "tier $1 found at several providers: $(cut -f2 <<<"$c" | tr '\n' ' ')- add one line '${3:-$1} <provider/model>' to $models"; return 0; }
  r="${SOLO_REGION:-}"
  [ -n "$r" ] || [ ! -f "$models" ] || r="$(awk '$1 == "region" {print $2; exit}' "$models")"
  # A named region keeps only its own models before the newest is taken, when any model ID carries a
  # prefix before claude- (eu., us.); a provider with bare IDs ignores it.
  if [ -n "$r" ] && awk -F'\t' '{i = index($2, "/")} substr($2, i + 1, 7) != "claude-" {f = 1} END {exit !f}' <<<"$c"; then
    all="$c"
    c="$(awk -F'\t' -v r="$r." '{i = index($2, "/")} substr($2, i + 1, length(r)) == r' <<<"$all")"
    [ -n "$c" ] || { no "${2:-}" "no $1 model for region $r among: $(cut -f2 <<<"$all" | tr '\n' ' ')- add one line '${3:-$1} <provider/model>' to $models"; return 0; }
  fi
  # The newest version; several entries left for it are region variants with no region named.
  c="$(awk -F'\t' -v k="$(tail -1 <<<"$c" | cut -f1)" '$1 == k {print $2}' <<<"$c")"
  [ "$(wc -l <<<"$c")" -eq 1 ] || { no "${2:-}" "tier $1 has several region variants: $(tr '\n' ' ' <<<"$c")- add one line 'region <prefix>' or '${3:-$1} <provider/model>' to $models, or set SOLO_REGION"; return 0; }
  m="$c"
  echo "${3:-$1}: $m (newest in opencode models)"
}

declare -A tier=()
# model_of <tier>|<family>.<tier> [optional]: m = its model, or empty; resolved once, and again when a
# tier an optional pick left empty is required. A family key takes its models file line, else the tier's
# model when that is of the family, else for claude the catalog pick.
model_of() {
  if [ -z "${tier[$1]+x}" ] || { [ -z "${tier[$1]}" ] && [ -z "${2:-}" ]; }; then
    mapped "$1"
    if [ -z "$m" ] && [[ "$1" != *.* ]]; then
      picked "$1" "${2:-}"
    elif [ -z "$m" ]; then
      local fam="${1%%.*}" t="${1#*.}"
      model_of "$t"
      if [[ "${m#*/}" != *"$fam"* ]]; then
        m=""
        [ "$fam" != claude ] || picked "$t" optional "$1"
      fi
    fi
    tier[$1]="$m"
  fi
  m="${tier[$1]}"
}

# family_of <model> [tier]: routes take aliases from any tier. Conflicting aliases mean unknown.
family_of() {
  local f alias
  if [ -f "$models" ]; then
    alias="$(awk -v t="${2:-}" -v id="${1%%#*}" '
      $1 ~ /^(claude|gpt)\.[^.]+$/ {
        split($1, a, "[.]")
        if (t && (a[2] != t || seen[$1]++)) next
        sub(/#.*/, "", $2)
        if ($2 == id) found[a[1]] = 1
      }
      END {
        if (!t && found["claude"] && found["gpt"]) print "unknown"
        else if (found["claude"]) print "claude"
        else if (found["gpt"]) print "gpt"
      }' "$models")"
    [ "$alias" != unknown ] || return 0
    [ -z "$alias" ] || { echo "$alias"; return; }
  fi
  for f in claude gpt; do [[ "${1#*/}" != *"$f"* ]] || { echo "$f"; return; }; done
}

declare -A built=()
# agent <src> <id> <model> <effort> [family]: writes the OpenCode subagent, its variant the model's pinned
# one, else the effort, its description naming the model and family; roles without Edit or Write cannot edit.
agent() {
  local tools; tools="$(fm "$1" tools)"
  built[$2]="$3"
  [[ "$3" == *"#"* ]] || built[$2]="$3#$4"
  {
    echo ---
    echo "description: $(fm "$1" description | adapt) Runs on ${3%%#*}${5:+, $5 family}."
    echo "mode: subagent"
    echo "model: ${built[$2]%#default}"
    [[ "$tools" =~ (^|[ ,])(Edit|Write)(,|$) ]] || printf 'permissions:\n  - action: edit\n    resource: "*"\n    effect: deny\n'
    echo ---
    body "$1" | adapt
  } >"$tmp/agents/$2.md"
}

for f in "$repo"/agents/*.md; do
  role="$(basename "$f" .md)" effort="$(fm "$f" effort)" hard="$(fm "$f" hard-effort)" base="$(fm "$f" model)"
  [ -n "$effort" ] && [ -n "$base" ] || die "$f: needs model and effort"
  model_of "$base"
  [ -n "$m" ] || die "no model for tier $base (role $role): add '$base <provider/model>' to $models"
  mine="$m" fam="$(family_of "$m" "$base")"
  agent "$f" "$role" "$m" "$effort" "$fam"
  [ -z "$hard" ] || agent "$f" "$role-hard" "$m" "$hard" "$fam"
  if [ "$(fm "$f" cross-family)" = true ]; then
    # A copy on the role's own model would retry the same model, so it is not written.
    for fam in claude gpt; do
      model_of "$fam.$base" optional
      copies="solo/$role-$fam${hard:+ and solo/$role-$fam-hard}"
      if [ -z "$m" ]; then echo "skipped $copies: no $fam model for $base"
      elif [ "$m" = "$mine" ]; then echo "skipped $copies: same model as solo/$role"
      else
        agent "$f" "$role-$fam" "$m" "$effort" "$fam"
        [ -z "$hard" ] || agent "$f" "$role-$fam-hard" "$m" "$hard" "$fam"
      fi
    done
  fi
  for t in $(fm "$f" opencode-tiers); do
    model_of "$t" optional
    if [ -n "$m" ]; then agent "$f" "$role-$t" "$m" "${hard:-$effort}" "$(family_of "$m" "$t")"
    else echo "skipped solo/$role-$t: no model for $t"; fi
  done
done

if [ -f "$models" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    read -r key role context m consent extra <<<"$line"
    [ "$key" = route ] || continue
    [[ "$role" =~ ^(planner|explorer|implementer|reviewer)$ &&
       "$context" =~ ^[a-z][a-z0-9-]*$ &&
       ( "$role" != reviewer || "$context" =~ ^(normal|hard)$ ) &&
       "$m" =~ ^[^/#]+/[^#]+#[A-Za-z0-9_-]+$ &&
       ( -z "$consent" || "$consent" = ask ) && -z "$extra" ]] || die "$models: malformed route: $line"
    for id in "${!built[@]}"; do
      [[ "${id%%-*}" != "$role" || "${built[$id]}" != "$m" ]] || continue 2
    done
    id="${m,,}"
    id="$role-${id//[^a-z0-9]/-}"
    [ -z "${built[$id]:-}" ] || die "$models: solo/$id names both ${built[$id]} and $m"
    agent "$repo/agents/$role.md" "$id" "$m" "" "$(family_of "$m")"
  done <"$models"
fi

new=()
for d in "$repo"/skills/*/; do
  s="$(basename "$d")"
  out="$tmp/skills/solo-$s"
  cp -R "$d" "$out"
  rm -f "$out"/scripts/*.test.sh "$out"/*/AGENTS.md
  for md in "$out"/*.md "$out"/*/*.md; do
    [ -f "$md" ] && [ "$md" != "$out/SKILL.md" ] || continue
    adapt "$s" <"$md" >"$md.new" && mv "$md.new" "$md"
  done
  for sh in "$out"/scripts/*.sh; do
    [ -f "$sh" ] || continue
    # Written back through cat, so the script keeps its mode.
    sed -E 's|\.\./\.\./([a-z0-9-]+)/scripts|../../solo-\1/scripts|g' "$sh" >"$sh.new" && cat "$sh.new" >"$sh" && rm "$sh.new"
  done
  {
    printf -- '---\nname: solo-%s\ndescription: %s\n---\n' "$s" "$(fm "$d/SKILL.md" description | adapt "$s")"
    body "$d/SKILL.md" | adapt "$s"
  } >"$out/SKILL.md"
  new+=("solo-$s")
done

mkdir -p "$tmp/plugins"
for p in "$repo"/opencode/plugins/solo-*.js; do
  cp "$p" "$tmp/plugins/"
  new+=("$(basename "$p")")
done
for f in "$tmp"/agents/*.md; do new+=("solo/${f##*/}"); done

# at <entry>: where a manifest entry lives, an agent file, a plugin file or a skill directory.
at() {
  if [[ "$1" == solo/* ]]; then echo "$cfg/agents/$1"
  elif [[ "$1" == *.js ]]; then echo "$cfg/plugins/$1"
  else echo "$skills/$1"; fi
}
own=()
if [ -f "$skills/.solo" ]; then
  while IFS= read -r e; do
    [[ "$e" =~ ^solo(-[a-z0-9-]+(\.js)?|/[a-z0-9-]+\.md)$ ]] || continue
    own+=("$e")
  done <"$skills/.solo"
fi
# A solo-named path no earlier run wrote is the user's: refuse before anything is replaced.
for e in "${new[@]}"; do
  [ ! -e "$(at "$e")" ] || [[ " ${own[*]} " == *" $e "* ]] || die "$(at "$e") exists and this installer did not write it (it is not in $skills/.solo): move it away and rerun"
done
# manifest <entry>…: replaces the manifest in one rename, so a reader sees the old list or the new one.
manifest() { printf '%s\n' "$@" >"$tmp/.solo" && mv -f "$tmp/.solo" "$skills/.solo"; }
# Until the swap ends, the manifest owns both lists: an interrupted run leaves nothing unowned.
manifest ${own[@]+"${own[@]}"} "${new[@]}"
for e in "${own[@]}"; do
  [ -e "$(at "$e")" ] && [[ " ${new[*]} " != *" $e "* ]] || continue
  rm -rf "$(at "$e")"
  echo "removed $(at "$e")"
done
mkdir -p "$cfg/agents/solo" "$cfg/plugins"
for e in "${new[@]}"; do
  if [[ "$e" == solo/* ]]; then src="$tmp/agents/${e#solo/}"
  elif [[ "$e" == *.js ]]; then src="$tmp/plugins/$e"
  else src="$tmp/skills/$e"; fi
  rm -rf "$(at "$e")"
  mv "$src" "$(at "$e")"
  echo "wrote $(at "$e")"
done
manifest "${new[@]}"
