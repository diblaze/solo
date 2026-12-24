#!/usr/bin/env bash
set -euo pipefail
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_COMMON_DIR GIT_PREFIX
script="$(cd "$(dirname "$0")" && pwd)/outcomes.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" PATH="$tmp/bin:$PATH"
mkdir -p "$tmp/bin" "$XDG_CONFIG_HOME/opencode/agents/solo"
printf '%s\n' --- 'model: mock/gpt-small#low' --- >"$XDG_CONFIG_HOME/opencode/agents/solo/implementer.md"
cat >"$tmp/bin/opencode" <<'STUB'
#!/usr/bin/env bash
echo "$3" >>"$HOME/calls"
case "$3" in
  */ses_model*/message*) jq -n --arg p "$provider" --arg m "$model" '{data:[{type:"assistant",model:{providerID:$p,id:$m}}],cursor:{next:null}}' ;;
  */ses_single*/message*) echo '{"data":[{"type":"assistant","model":{"providerID":"mock","id":"gpt-large","variant":"high"}}],"cursor":{"next":null}}' ;;
  */ses_other*/message*) echo '{"data":[{"type":"assistant","model":{"providerID":"mock","id":"other","variant":"low"}}],"cursor":{"next":null}}' ;;
  */ses_empty/message*) echo '{"data":[],"cursor":{"next":null}}' ;;
  */ses_bad/message*) echo '{"data":[{"type":"assistant","model":{"providerID":"mock","id":"../private/file","variant":{"text":"private"}}}],"cursor":{"next":null}}' ;;
  */ses_partial/*cursor=*) exit 1 ;;
  *cursor=next%2Fpage) echo '{"data":[{"type":"assistant","model":{"providerID":"mock","id":"second","variant":"medium"},"time":{"created":2000,"completed":4000},"content":[] }],"cursor":{"next":null}}' ;;
  */message*) echo '{"data":[{"type":"assistant","model":{"providerID":"mock","id":"gpt-large","variant":"high"},"time":{"created":1000,"completed":2000},"content":[{"type":"text","text":"private prompt"},{"type":"tool","input":{"path":"private/file"}}]}],"cursor":{"next":"next/page"}}' ;;
  *) echo '{"data":{"agent":"solo/implementer","title":"private title"}}' ;;
esac
STUB
chmod +x "$tmp/bin/opencode"
git init -q "$tmp/repo"
cd "$tmp/repo"
log="$XDG_STATE_HOME/solo/routing-outcomes.jsonl"
case="Attempt recorded"
fail() { echo "FAIL: $case: $*" >&2; exit 1; }
add() { bash "$script" add "$@"; }
add ses_one hard pass --label contract
[[ -s $log ]] || fail "missing local attempt record"
jq -es 'length == 1 and (.[0] | .type == "attempt" and .level == "hard" and .label == "contract"
  and .result == "pass" and .after == null and .elapsed == 3 and (.id | test("^[a-f0-9]{40}([a-f0-9]{24})?$"))
  and .selected == {model:"mock/gpt-small",variant:"low"}
  and .actual == [{model:"mock/gpt-large",variant:"high"},{model:"mock/second",variant:"medium"}])' "$log" >/dev/null || fail fields

case="Stored outside the repository"
[[ $(stat -c %a "$log") == 600 && -z $(find . -name '*outcomes*') && -z $(git status --short) ]] || fail location

case="Retry and escalation marked"
add ses_retry normal fail --after error
add ses_escalated heavy blocked --after fail
jq -es 'map(.after) == [null,"error","fail"] and map(.result) == ["pass","fail","blocked"]' "$log" >/dev/null || fail attribution

case="Unreadable session kept as unknown"
for id in ses_partial ses_empty ses_bad; do add "$id" light error; done
jq -es 'length == 6 and all(.[3:][]; .result == "error" and .actual == null and .elapsed == null)' "$log" >/dev/null || fail unknown

case="No content stored"
if rg -q 'private|ses_|next/page|content|prompt|title' "$log"; then fail leak; fi

case="Invalid input not recorded"
invalid() {
  local reason=$1 warning
  shift
  warning=$(add "$@" 2>&1)
  [[ $warning == *"$reason"* && $warning != *$'\n'* ]] || fail "$reason warning"
}
invalid session ../bad hard pass
invalid level ses_one large pass
invalid result ses_one hard invalid
invalid label ses_one hard pass --label ../bad
invalid after ses_one hard pass --after pass
[[ $(wc -l <"$log") == 6 ]] || fail write

case="Recording failure does not block"
XDG_STATE_HOME="$log" invalid state ses_one hard pass

case="Nested and versioned model IDs"
pin="$XDG_CONFIG_HOME/opencode/agents/solo/implementer.md"
session=0
for id in openrouter/openai/gpt-5 vertex/claude-sonnet@20250929 openrouter/~openai/gpt-sol-latest cloudflare-workers-ai/@cf/openai/gpt-oss-120b; do
  printf '%s\n' --- "model: $id#high" --- >"$pin"
  provider=${id%%/*} model=${id#*/} add "ses_model_$((++session))" hard pass
  jq -es --arg id "$id" 'last | .selected == {model:$id,variant:"high"} and .actual == [{model:$id,variant:null}]' "$log" >/dev/null || fail "$id"
done
case="Unsafe model IDs stay unknown"
for bad in '/private' 'a/../private' 'a//private' 'a/./private' 'a b' $'\nprivate' $'a\tb'; do
  printf '%s\n' --- "model: mock/$bad" --- >"$pin"
  provider=mock model="$bad" add "ses_model_$((++session))" hard error
  jq -es 'last | .actual == null and .selected == null' "$log" >/dev/null || fail "unsafe model"
done
printf '%s\n' --- 'model: mock/gpt-small#low' --- >"$pin"

case="Recording turned off"
before=$(<"$log")
: >"$HOME/calls"
for pref in 'outcomes off # private' 'outcomes' 'outcomes off extra' 'outcomes typo' 'outcomes off'; do
  echo "$pref" >"$XDG_CONFIG_HOME/opencode/solo-models"
  add ses_off normal pass 2>"$tmp/warning"
  [[ ! -s $HOME/calls && $(<"$log") == "$before" ]] || fail "$pref"
done
rm "$XDG_CONFIG_HOME/opencode/solo-models"

add ses_single hard pass --label contract
add ses_single hard fail --label contract
add ses_single2 hard blocked --label contract
add ses_single3 hard fail --label contract --after error
add ses_single4 hard pass --label contract --after fail
add ses_other hard error --label contract
review() { bash "$script" review "$@" solo/reviewer <<<'{"actual":{"model":"vertex/claude-sonnet@20250929","variant":"low"}}'; }
review ses_other1 1 2 0 mixed
review ses_other2 0 0 1 mixed
review ses_other3 0 1 0 cloudflare-workers-ai/@cf/openai/gpt-oss-120b
before=$(<"$log")
for bad in 'mock/../private' 'mock/a b' $'mock/a\nmock/private'; do
  review ses_unsafe 0 0 0 "$bad" 2>"$tmp/warning"
  [[ $(<"$log") == "$before" && $(<"$tmp/warning") == *editor* ]] || fail "unsafe editor"
done

echo 'outcomes off' >"$XDG_CONFIG_HOME/opencode/solo-models"
: >"$HOME/calls"

case="Counts shown"
stats=$(bash "$script" stats)
row() { rg -Fxq -- "$1" <<<"$stats" || fail "missing row: $1"; }
row 'attempt hard contract mock/gpt-large#high first n=2 pass=1 fail=0 blocked=1 error=0'
row 'attempt hard contract mock/gpt-large#high retry n=1 pass=0 fail=1 blocked=0 error=0'
row 'attempt hard contract mock/gpt-large#high escalation n=1 pass=1 fail=0 blocked=0 error=0'
row 'attempt hard contract mock/other#low first n=1 pass=0 fail=0 blocked=0 error=1'
row 'attempt hard contract mixed first n=1 pass=1 fail=0 blocked=0 error=0'
row 'attempt light - unknown first n=3 pass=0 fail=0 blocked=0 error=3'
row 'attempt hard - openrouter/openai/gpt-5 first n=1 pass=1 fail=0 blocked=0 error=0'
row 'attempt hard - openrouter/~openai/gpt-sol-latest first n=1 pass=1 fail=0 blocked=0 error=0'
row 'attempt hard - vertex/claude-sonnet@20250929 first n=1 pass=1 fail=0 blocked=0 error=0'
row 'review vertex/claude-sonnet@20250929#low editor=mixed n=2 reported CRIT=1 WARN=2 CUT=1'
row 'review vertex/claude-sonnet@20250929#low editor=cloudflare-workers-ai/@cf/openai/gpt-oss-120b n=1 reported CRIT=0 WARN=1 CUT=0'
[[ $stats != *%* && $(<"$XDG_CONFIG_HOME/opencode/solo-models") == 'outcomes off' ]] || fail preferences

case="Damaged record skipped"
valid=$stats
jq -c 'select(.type == "review") | .editor = "mock/../private"' "$log" >"$tmp/bad"
{ echo broken; cat "$tmp/bad" "$log"; } >"$tmp/damaged"
mv "$tmp/damaged" "$log"
stats=$(bash "$script" stats)
[[ $stats == "$valid"$'\nskipped=4' ]] || fail "$stats"

case="Invalid stats and clear requests diagnose failure"
reject() {
  if bash "$script" "$@" 2>"$tmp/error"; then fail "accepted $*"; fi
  [[ -s $tmp/error ]] || fail "silent $*"
}
for op in stats clear; do
  reject "$op" extra
  XDG_STATE_HOME=relative reject "$op"
  XDG_STATE_HOME="$log" reject "$op"
done

case="Records cleared"
bash "$script" clear
[[ ! -e $log ]] || fail retained

case="No records"
[[ $(bash "$script" stats) == 'No records.' && ! -s $HOME/calls ]] || fail empty
echo "outcomes tests passed"
