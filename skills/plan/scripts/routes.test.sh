#!/usr/bin/env bash
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" PATH="$tmp/bin:$PATH"
cfg="$XDG_CONFIG_HOME/opencode"
mkdir -p "$cfg" "$tmp/bin"
printf '#!/usr/bin/env bash\nexit 1\n' >"$tmp/bin/opencode"
chmod +x "$tmp/bin/opencode"
cat >"$cfg/solo-models" <<'EOF'
haiku acme/claude-small
sonnet acme/claude-medium
opus acme/claude-large
fable acme/giant#high
claude.custom acme/giant
gpt.custom other/tiny#low
route implementer hard other/gpt-mini#high
route implementer hard acme/claude-large#high
route implementer hard acme/giant#high
route planner hard acme/claude-large#high
route planner hard other/gpt-mini#high
route planner heavy acme/claude-Fable#high
route implementer normal other/gpt-mini#low
route implementer ui other/tiny#default ask
route implementer ui other/tiny#high
route implementer ui acme/claude-large#high
route implementer docs other/tiny#default ask
route implementer heavy other/gpt-mini#max
route implementer heavy acme/giant#high
route reviewer normal other/tiny#default ask
route reviewer hard acme/giant#high
EOF
bash "$repo/opencode/install.sh" >/dev/null
script="$cfg/skills/solo-plan/scripts/routes.sh"
models="$cfg/solo-models"
cp "$models" "$tmp/original"
fail() { echo "FAIL: $case: $*" >&2; exit 1; }
check() {
  local result
  result="$("$script" pick "${@:2}")" || fail "$*"
  [[ -n $result ]] && jq -e "$1" <<<"$result" >/dev/null || fail "$* got $result"
}
refuse() {
  local rc=0
  "$script" "$@" >"$tmp/out" 2>"$tmp/err" || rc=$?
  [[ $rc == 2 && ! -s $tmp/out && -s $tmp/err ]] || fail "$* returned $rc"
}
case="First preference picked"
[[ -x $script ]] || fail "installer supplied no route picker"
mini=solo/implementer-other-gpt-mini
check '.agent == "solo/implementer-other-gpt-mini-high" and .ask == false' implementer hard
check '.agent == "solo/planner" and .model == "acme/claude-large"' planner hard
"$script" list reviewer | jq -se 'length == 2 and .[0].context == "normal" and .[0].family == "gpt"
  and .[0].agent == "solo/reviewer-other-tiny-default" and all(.ask)' >/dev/null || fail list
refuse pick reviewer hard

case="Preference without an agent skipped"
sed -i "s|$mini-high.md|solo/implementer-missing.md|" "$cfg/skills/.solo"
check '.agent == "solo/implementer-opus" and (.reason | contains("not installed"))' implementer hard
check '.agent == null' implementer hard --use "$mini-high"
echo "$mini-high.md" >>"$cfg/skills/.solo"
sed -i 's|^model: .*|model: other/gpt-mini#low|' "$cfg/agents/$mini-high.md"
check '.agent == "solo/implementer-opus"' implementer hard
sed -i 's|^model: .*|model: other/gpt-mini#high|' "$cfg/agents/$mini-high.md"
rm "$cfg/agents/solo/reviewer-other-tiny-default.md"
"$script" list reviewer | jq -se 'length == 2 and .[0].agent == null' >/dev/null || fail "stale reviewer"

case="Malformed preference refused at pick"
for line in 'route other hard a/b#x' 'route explorer ui a/b' 'route reviewer ui a/b#x' 'route planner ui a/b#x ask extra'; do
  echo "$line" >>"$models"
  refuse pick implementer hard
  rg -qF "$line" "$tmp/err" || fail "$line"
  cp "$tmp/original" "$models"
done
case="Label preferred over level"
check '.context == "ui" and .agent == "solo/implementer-other-tiny-default"' implementer normal --label ui
check '.context == "normal" and .agent == "solo/implementer-other-gpt-mini-low"' implementer normal
case="Unmatched label explained"
check '.context == "normal" and .agent == "solo/implementer-other-gpt-mini-low"
  and (.reason | contains("no route for label api") and contains("normal preference 1"))' implementer normal --label api
check '.agent == null and (.reason | contains("no route for label api"))' explorer light --label api
case="No route keeps the usual agent"
check '.agent == null and (.reason | length > 0)' explorer light
case="Pick carries its reason"
check '.agent == "solo/implementer-opus" and .model == "acme/claude-large" and .family == "claude"
  and (.reason | contains("hard") and contains("2") and contains("other/gpt-mini") and (contains("\n") | not))' \
  implementer hard --skip "$mini-high"

case="Fable preference asks first"
check '.ask' planner heavy
check '.ask == false' planner heavy --use acme/claude-Fable
check '.ask and .agent == "solo/implementer-fable"' implementer heavy --use claude
case="Marked preference asks first"
check '.ask and .family == "gpt"' implementer normal --label ui
case="Declined preference skipped"
check '.model == "other/gpt-mini" and .context == "normal"' implementer normal --label docs --skip solo/implementer-other-tiny-default
case="Override by family"
check '.agent == "solo/implementer-opus" and (.reason | contains("override") and contains("hard preference 2"))' implementer hard --use claude
case="Override by model or agent"
check '.agent == "solo/implementer" and .context == "hard"' implementer hard --use acme/claude-medium
check '.agent == "solo/implementer-hard"' implementer hard --use solo/implementer-hard
check '.agent == "solo/implementer-other-gpt-mini-low"' implementer light --use "$mini-low"
case="Override without a match"
for id in solo/planner acme/unavailable; do
  check ".agent == null and (.reason | contains(\"$id\"))" implementer hard --use "$id"
done
refuse pick implementer hard --use claude --skip "$mini-high"
refuse pick implementer hard --failed "$mini-low" --use gpt

case="Next preference after a provider error"
check '.agent == "solo/implementer-opus" and (.skipped | length == 2)' implementer normal --label ui --skip solo/implementer-other-tiny-default
case="Every preference unavailable"
check '.agent == null' implementer hard --skip "$mini-high" --skip solo/implementer-opus --skip solo/implementer-fable
case="Failed check moves up a level"
check '.agent == "solo/implementer-opus"' implementer normal --failed "$mini-high"
sed -i '/^route implementer hard /d' "$models"
check '.context == "heavy" and .agent == "solo/implementer-other-gpt-mini-max"' implementer normal --label ui --failed "$mini-low"
check '.ask and .agent == "solo/implementer-fable"' implementer normal --failed "$mini-low" --skip "$mini-max"
case="Second failed check stops routing"
check '.agent == null' implementer normal --failed "$mini-low" --failed "$mini-max"
check '.agent == null' implementer heavy --failed "$mini-max"
rm "$models"
check '.agent == null' implementer hard
echo "routes tests passed"
