#!/usr/bin/env bash
# Usage: outcomes.sh add <session> <level> <pass|fail|blocked|error> [--label label] [--after fail|error]
#        outcomes.sh review <session> <crit> <warn> <cut> <editor|mixed|unknown> <agent> (reduced turns on stdin)
#        outcomes.sh stats | clear
set -euo pipefail

model_re='[A-Za-z0-9_][A-Za-z0-9_.:-]*(/[A-Za-z0-9_@~][A-Za-z0-9_.:@~-]*)+'
log="${XDG_STATE_HOME:-$HOME/.local/state}/solo/routing-outcomes.jsonl"
case ${1:-} in
  stats|clear)
    [[ $# == 1 ]] || { echo "usage: outcomes.sh $1" >&2; exit 1; }
    [[ $log == /* ]] || { echo "outcomes.sh: expected absolute state path" >&2; exit 1; }
    dir=${log%/*}
    while [[ -n $dir && ! -e $dir && ! -L $dir ]]; do dir=${dir%/*}; done
    [[ -d ${dir:-/} && -x ${dir:-/} && ! -L $log && (! -e $log || -f $log) ]] ||
      { echo "outcomes.sh: invalid state file" >&2; exit 1; }
    if [[ $1 == clear ]]; then rm -f -- "$log"; exit 0; fi
    if [[ ! -e $log ]]; then echo "No records."; exit 0; fi
    jq -Rn -r --arg model "$model_re" '
      def matches(re): type == "string" and test(re);
      def model: matches("\\A" + $model + "\\z");
      def count: type == "number" and isfinite and . >= 0 and . == floor;
      def identity:
        (.model | model) and has("variant") and
        (.variant == null or (.variant | matches("\\A[A-Za-z0-9_][A-Za-z0-9_.:-]*\\z")));
      def valid:
        (.id | matches("^[a-f0-9]{40}([a-f0-9]{24})?\\z")) and
        has("actual") and (.actual == null or (.actual | type == "array" and length > 0 and all(.[]; identity))) and
        (if .type == "attempt" then
           (.level | matches("^(light|normal|hard|heavy)\\z")) and
           has("label") and (.label == null or (.label | matches("^[a-z][a-z0-9-]*\\z"))) and
           (.result | matches("^(pass|fail|blocked|error)\\z")) and
           has("after") and (.after == null or .after == "error" or .after == "fail")
         else .type == "review" and (.editor == "mixed" or .editor == "unknown" or (.editor | model))
           and all(.crit,.warn,.cut; count) end);
      def actual:
        if .actual == null then "unknown" elif (.actual | length) > 1 then "mixed"
        else .actual[0] | .model + (if .variant then "#" + .variant else "" end) end;
      def key:
        if .type == "attempt" then
          [.type,.level,(.label // "-"),actual,
           (if .after == "error" then "retry" elif .after == "fail" then "escalation" else "first" end)]
        else [.type,actual,"editor=" + .editor] end;
      def total(result): map(select(.result == result)) | length;
      [inputs | try (fromjson | if valid then . else null end) catch null]
      | (map(select(. == null)) | length) as $skipped
      | map(select(. != null)) | unique_by(.id)
      | (if length == 0 then "No records." else
           group_by(key)[] | (.[0] | key | join(" ")) + " n=\(length) " +
           (if .[0].type == "attempt" then
              "pass=\(total("pass")) fail=\(total("fail")) blocked=\(total("blocked")) error=\(total("error"))"
            else "reported CRIT=\(map(.crit)|add) WARN=\(map(.warn)|add) CUT=\(map(.cut)|add)" end)
         end), (if $skipped > 0 then "skipped=\($skipped)" else empty end)
    ' "$log"
    exit 0 ;;
esac

# Only validated model metadata and timestamps leave the API pipe.
turns() {
  local query=order=asc seen=" " page cursor
  local filter='
    def require(ok): if ok then . else error("invalid metadata") end;
    def token: type == "string" and test("\\A[A-Za-z0-9_][A-Za-z0-9_.:-]*\\z");
    def millis: if type == "number" and . >= 0 then . else null end;
    def turn:
      {actual:(.actual | require(.model | type == "string" and test("\\A" + $model + "\\z"))
         | {model, variant:(.variant | if token then . else null end)}),
       start:(.start | millis), end:(.end | millis)};
  '
  if [[ $role == reviewer ]]; then
    jq -c --arg model "$model_re" "$filter"'turn'
    return
  fi
  while :; do
    page=$(opencode api get "/api/session/$session/message?type=assistant&$query" | jq -ce --arg model "$model_re" "$filter"'
      require((.data | type == "array") and (.cursor | type == "object" and has("next")))
      | {next:(.cursor.next | require(. == null or (type == "string" and length > 0)) | if . then @uri else "" end),
         turns:[.data[] | require(.type == "assistant")
           | {actual:(.model | require(.providerID | token) | {model:(.providerID + "/" + .id), variant}),
              start:.time.created, end:.time.completed} | turn]}') || return 1
    jq -c '.turns[]' <<<"$page" || return 1
    cursor=$(jq -r '.next' <<<"$page") || return 1
    [[ -n $cursor ]] || break
    [[ $seen != *" $cursor "* ]] || return 1
    seen+="$cursor "
    query="cursor=$cursor"
  done
}

selected() {
  local agent=${1:-} file pin
  if [[ $role == implementer ]]; then
    agent=$(opencode api get "/api/session/$session" | jq -er '
      .data.agent | select(test("\\Asolo/implementer(-[a-z0-9-]+)?\\z"))') || return 1
  fi
  [[ $agent =~ ^solo/$role(-[a-z0-9-]+)?$ ]] || return 1
  file="$cfg/agents/$agent.md"
  [[ -f $file && ! -L $file ]] || return 1
  pin=$(awk 'NR == 1 {if ($0 != "---") exit; next}
    /^model: / {pin=substr($0,8); count++}
    /^---$/ {if (count == 1) print pin; exit}' "$file") || return 1
  [[ $pin =~ ^$model_re(#([A-Za-z0-9_-]+))?$ ]] || return 1
  jq -cn --arg model "${pin%%#*}" --arg variant "${BASH_REMATCH[3]:-}" \
    '{$model,variant:(if $variant != "" then $variant else null end)}'
}

warn() { echo "outcomes.sh: $1" >&3; exit 0; }
exec 3>&2 2>/dev/null
trap 'warn "could not record outcome in local state"' ERR
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
if [[ -f $cfg/solo-models ]]; then
  if rg -q '^\s*outcomes\s+off(\s+#.*)?\s*$' "$cfg/solo-models"; then exit 0
  elif [[ $? != 1 ]]; then warn "cannot read preferences"
  elif rg -q '^\s*outcomes\b' "$cfg/solo-models"; then warn "invalid outcomes preference; recording disabled"
  elif [[ $? != 1 ]]; then warn "cannot read preferences"; fi
fi

session=${2:-}
[[ $session =~ ^ses_[A-Za-z0-9_-]+$ ]] || warn "invalid session ID"
case ${1:-} in
  add)
    role=implementer level=${3:-} result=${4:-} label="" after=""
    [[ $level =~ ^(light|normal|hard|heavy)$ ]] || warn "invalid level"
    [[ $result =~ ^(pass|fail|blocked|error)$ ]] || warn "invalid result"
    shift 4
    while (($#)); do
      case $1 in
        --label) [[ -z $label && ${2:-} =~ ^[a-z][a-z0-9-]*$ ]] || warn "invalid label"; label=$2 ;;
        --after) [[ -z $after && ${2:-} =~ ^(fail|error)$ ]] || warn "invalid after"; after=$2 ;;
        *) warn "invalid option" ;;
      esac
      shift 2
    done
    fields=$(jq -cn --arg level "$level" --arg result "$result" --arg label "$label" --arg after "$after" '
      {type:"attempt",$level,$result,label:($label | select(. != "") // null),after:($after | select(. != "") // null)}') ;;
  review)
    role=reviewer
    [[ $# == 7 && $3 =~ ^[0-9]+$ && $4 =~ ^[0-9]+$ && $5 =~ ^[0-9]+$ ]] || warn "invalid review counts"
    [[ $6 =~ ^(mixed|unknown|$model_re)$ ]] || warn "invalid editor"
    fields=$(jq -cn --arg crit "$3" --arg warn "$4" --arg cut "$5" --arg editor "$6" '
      {type:"review",crit:($crit|tonumber),warn:($warn|tonumber),cut:($cut|tonumber),$editor}') ;;
  *) warn "invalid operation" ;;
esac

id=$(git hash-object --stdin <<<"$session")
pin=$(selected "${7:-}") || pin=null
metadata=$(turns | jq -sc '
  {actual:(if length > 0 then map(.actual) | unique else null end),
   elapsed:(if (.[0].start != null and .[-1].end != null and .[-1].end >= .[0].start)
            then (.[-1].end - .[0].start) / 1000 else null end)}') || metadata='{"actual":null,"elapsed":null}'
entry=$(jq -cn --arg id "$id" --argjson selected "$pin" --argjson fields "$fields" \
  --argjson metadata "$metadata" '$fields + {$id,$selected} + $metadata')
umask 077
[[ $log == /* && ! -L $log && (! -e $log || -f $log) ]] || warn "invalid state file"
mkdir -p "${log%/*}"
if [[ -f $log ]]; then chmod 600 "$log"; fi
printf '%s\n' "$entry" >>"$log"
