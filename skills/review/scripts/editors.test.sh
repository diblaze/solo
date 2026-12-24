#!/usr/bin/env bash
set -euo pipefail
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_COMMON_DIR GIT_PREFIX
root="$(cd "$(dirname "$0")/../../.." && pwd)"
script="$root/skills/review/scripts/editors.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" XDG_CONFIG_HOME="$tmp/config" OPENCODE_SESSION_ID=ses_delegate
export XDG_STATE_HOME="$tmp/state"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_COMMITTER_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_EMAIL=test@example.invalid
mkdir -p "$XDG_CONFIG_HOME/opencode"
cd "$tmp"
cat >opencode <<'STUB'
#!/usr/bin/env bash
set -eu
[[ $1 == models ]] && exit 0
echo "$3" >>"$XDG_CONFIG_HOME/calls"
id=${3#/api/session/}
id=${id%%/*}
[[ $id != ses_offline ]] || exit 1
case "$id" in
  ses_review*|ses_routed|ses_overlap|ses_failed|ses_blank|ses_nocheck|ses_foreign|ses_named*|ses_format|ses_checked)
    agent=solo/reviewer
    parent=ses_parent outcome=succeeded model=opus
    text=$'No findings.\nChecked: full diff'
    case "$id" in
      ses_review_counts) text=$'`private:1`: **CRIT**: parser drops b.sh:2: WARN: text\nf:2-3,5: WARN: issue\nf:6: WARN: issue\nCUT: not a finding\nChecked: full diff' ;;
      ses_review_mixed) text=$'f:7: CUT: remove\nChecked: full diff' ;;
      ses_routed) agent=solo/reviewer-p-claude-small-medium; model=claude-small ;;
      ses_overlap) model=gpt-review ;;
      ses_foreign) parent=ses_other ;;
      ses_failed) outcome=failed ;;
      ses_blank) text='' ;;
      ses_nocheck) text='I will check now.' ;;
      ses_checked) text='Checked: full diff' ;;
      ses_format) text=$'`f:1-3,5`: **WARN**: bad result\n**Checked:**\n- full diff' ;;
      ses_named) agent=custom; text='**No findings.**' ;;
      ses_namedblocked) agent=custom; text='Blocked: no diff' ;;
      ses_namedoverlap) agent=custom; model=gpt-edit ;;
    esac
    if [[ $3 == */message* ]]; then
      if [[ $id == ses_review_sparse ]]; then
        echo '{"cursor":{"next":null},"data":[{"agent":"solo/reviewer","type":"assistant","finish":"stop","model":{"providerID":"openrouter","id":"~anthropic/claude-sonnet@20250929"},"time":"private","content":[{"type":"text","text":"No findings.\nChecked: full diff"}]}]}'
        exit
      fi
      jq -n --arg m "$model" --arg t "$text" --arg a "$agent" '{cursor:{next:null},data:[{agent:$a,type:"assistant",finish:"stop",model:{providerID:"p",id:$m,variant:"high"},time:{created:1000,completed:4000},content:[{type:"text",text:$t}]}]}'
    else
      jq -n --arg id "$id" --arg p "$parent" --arg o "$outcome" --arg a "$agent" '{data:{id:$id,parentID:$p,outcome:$o,agent:$a,model:{providerID:"p",id:"opus"}}}'
    fi
    exit ;;
esac
if [[ $3 != */message* ]]; then
  jq -n --arg id "$id" '{data:{id:$id,parentID:"ses_parent",model:{providerID:"p",id:"claude-selected"},outcome:"succeeded"}}'
  exit
fi
next=null model=gpt-edit completed=9999999999999
case "$id" in
  ses_lookup)
    echo during >>file
    jq -n 'now * 1000 | floor' >"$XDG_CONFIG_HOME/during" ;;
  ses_during) model=claude-during; completed=$(<"$XDG_CONFIG_HOME/during") ;;
  ses_delegate)
    jq -n '{cursor:{next:null},data:[{type:"assistant",model:{providerID:"p",id:"claude-parent"},content:[("shell","subagent")|{type:"tool",name:.,state:{status:"completed",metadata:{sessionID:"ses_child"}},time:{completed:9999999999999}}]}]}'
    exit ;;
  ses_parent) model=claude-inline ;;
  ses_paged)
    if [[ $3 == *cursor=last* ]]; then echo '{"data":[],"cursor":{"next":null}}'; exit; fi
    model=claude-inline next='"last"' ;;
  ses_alias) model=opus ;;
  ses_unmapped) model=vendor/other@20250929 ;;
  ses_empty) echo '{"data":[],"cursor":{}}'; exit ;;
  ses_switch|ses_broken)
    if [[ $3 == *cursor=second* ]]; then
      [[ $id != ses_broken ]] || exit 1
      model=claude-first
    else model=gpt-second next='"second"'; fi ;;
esac
jq -n --arg m "$model" --argjson n "$next" --argjson completed "$completed" '{cursor:{next:$n},data:[{type:"assistant",model:{providerID:"p",id:$m},content:[{type:"tool",name:"patch",state:{status:"completed"},time:{$completed}}]}]}'
STUB
chmod +x opencode
git init -qb main repo
cd repo
git config user.name test
git config user.email test@example.invalid
echo old >deleted
git add deleted
git commit -qm base
git branch base
fail() { echo "FAIL: $case: $*" >&2; exit 1; }
expect() { [[ $out == *"$1"* ]] || fail "expected $1 in $out"; }
record() { out="$(bash "$script" record base "$1" 2>&1)" || fail "$out"; }

case="Bad evidence input refused"
for args in 'record base ../x' 'record missing ses_child' 'bogus base ses_child'; do
  read -ra argv <<<"$args"
  if out="$(bash "$script" "${argv[@]}" 2>&1)"; then fail "$args accepted"; fi
  case "$args" in
    *../x) expect 'invalid session ID' ;;
    *missing*) expect 'unknown base' ;;
    bogus*) expect 'unknown operation' ;;
  esac
done
git worktree add -q --detach ../detached
if out="$(cd ../detached && bash "$script" record base ses_child 2>&1)"; then fail detached; fi
expect 'detached checkout'
if compgen -G '.git/solo-editors-*' >/dev/null; then fail "unexpected evidence"; fi
[[ ! -e $XDG_CONFIG_HOME/calls ]] || fail "unexpected lookup"
case="Delegated edits recorded"
record unknown
echo child >'with space'
ln -s missing link
rm deleted
record ses_child
expect p/gpt-edit
[[ $out != *claude* ]] || fail "counted parent housekeeping or selected model"
case="Evidence survives commit and resume"
git add -A
git commit -qm edits
echo more >>'with space'
record ses_child
git add -u
git commit -q --fixup HEAD
GIT_SEQUENCE_EDITOR=: git rebase -qi --autosquash base
record unknown
expect p/gpt-edit
[[ -z $(git status --porcelain) && $out != *unknown* ]] || fail "$out"
case="Plan files not counted"
mkdir -p openspec/changes/test
echo plan >openspec/changes/test/design.md
record ses_parent
[[ $out != *claude-inline* ]] || fail "$out"
case="Inline edits recorded"
echo inline >>'with space'
record ses_parent
expect p/claude-inline
case="Fallback edits recorded for both"
expect p/gpt-edit
case="Model switched between edit turns"
echo switch >switched
record ses_switch
expect p/claude-first
expect p/gpt-second
case="Earlier edits unknown on resume"
echo stale >switched
echo unrecorded >earlier
git add earlier
git commit -qm earlier
record unknown
expect unknown
expect earlier
expect switched
case="Session evidence unavailable"
for id in ses_offline ses_empty ses_broken; do
  echo gap >"$id"
  record "$id"
  if [[ $id == ses_empty ]]; then expect 'no finished edit-capable call since last record'
  else expect 'session evidence unavailable or incomplete'; fi
  expect unknown
  expect "$id"
done
case="GPT edits get a Claude reviewer"
cfg="$XDG_CONFIG_HOME/opencode"
cat >"$cfg/solo-models" <<'MODELS'
haiku p/haiku
sonnet p/gpt-edit
opus p/opus
claude.opus p/opus
gpt.opus p/gpt-review
MODELS
bash "$root/opencode/install.sh" >/dev/null
script="$cfg/skills/solo-review/scripts/editors.sh"
route() { out="$(bash "$script" route base "$@")" || fail "$out"; }
verify() { out="$(OPENCODE_SESSION_ID=ses_parent bash "$script" verify base "$1" "${2:-solo/reviewer}")" || fail "$out"; }
field() { jq -e "$1" <<<"$out" >/dev/null || fail "expected $1 in $out"; }
fresh() {
  cd "$tmp"
  git init -qb main "$1"
  cd "$1"
  git -c user.name=test -c user.email=test@example.invalid commit -qm base --allow-empty
  git branch base
  record unknown
  echo change >file
  record "$2"
}
case="Concurrent parent patch counts alongside child"
OPENCODE_SESSION_ID=ses_parent fresh concurrent ses_child
expect p/claude-inline
expect p/gpt-edit
verify ses_review_concurrent
field '.status == "not independent"'
case="Missing parent evidence leaves a gap"
for id in ses_offline ses_empty; do
  OPENCODE_SESSION_ID="$id" fresh "$id" ses_child
  expect 'parent session evidence unavailable or incomplete'
  route
  field '.ask and .unknown == ["file"] and .editorFamilies == ["gpt"]'
done
case="An empty terminal page preserves earlier parent turns"
OPENCODE_SESSION_ID=ses_paged fresh paged ses_child
route
field '(.gap | not) and .editorFamilies == ["claude","gpt"]'
case="An edit during lookup counts next time"
fresh lookup ses_lookup
record ses_during
expect p/claude-during
case="A clean record resets stale branch evidence"
fresh reset ses_parent
rm file
record unknown
echo change >file
record ses_child
route
field '.editorFamilies == ["gpt"] and (.ask | not)'
case="Removed scratch files do not taint unchanged or later edits"
fresh scratch ses_child
echo scratch >scratch
record ses_parent
rm scratch
record unknown
route
field '.editorFamilies == ["gpt"] and (.ask | not)'
echo later >>file
record ses_child
route
field '.editorFamilies == ["gpt"] and (.ask | not)'
case="Rename plus edit preserves authorship"
fresh delegated ses_child
git add file
git commit -qm added
git mv file moved
echo edit >>moved
record ses_parent
route
field '.editorFamilies == ["claude","gpt"]'
case="Rename onto changed path preserves unknown attribution"
fresh overwrite unknown
echo old >target
record ses_child
mv file target
echo edit >>target
record ses_child
route
field '.unknown == ["target"]'
case="Unrecorded child leaves a gap"
fresh missed ses_delegate
expect unknown
case="Plan-only diff and protected paths"
fresh plans unknown
mkdir openspec
mv file openspec/plan
route
expect 'no counted edits'
echo example >.env.example
record ses_child
expect p/gpt-edit
echo protected >.env
record ses_child
expect '".env"'
case="Stale local base"
fresh stale unknown
echo upstream >upstream
git add upstream
git commit -qm upstream
git update-ref refs/remotes/origin/base HEAD
record unknown
[[ $out != *upstream* ]] || fail "$out"
case="Damaged evidence"
fresh damaged ses_child
echo '{' >> "$(git rev-parse --git-common-dir)"/solo-editors-*.jsonl
route
field '.ask == true'
case="GPT edits get a Claude reviewer"
fresh normal ses_child
sed -i 's/^opus p\/opus/opus p\/gpt-review/' "$cfg/solo-models"
bash "$root/opencode/install.sh" >/dev/null
route
field '.reviewers == ["solo/reviewer-claude"]'
route --hard
field '.reviewers == ["solo/reviewer-claude-hard"]'
sed -i 's/^opus p\/gpt-review/opus p\/opus/' "$cfg/solo-models"
bash "$root/opencode/install.sh" >/dev/null
route
field '.reviewers == ["solo/reviewer"] and .ask == false'
case="Reviewer preference of the independent family"
printf '%s\n' 'route reviewer normal p/gpt-small#medium' 'route reviewer normal p/claude-small#medium' >>"$cfg/solo-models"
bash "$root/opencode/install.sh" >/dev/null
route
field '.reviewers == ["solo/reviewer-p-claude-small-medium"] and .ask == false'
field '.candidates[0] | .context == "normal" and .position == 2 and .skipped == ["p/gpt-small"]'
route --hard
field '.reviewers == ["solo/reviewer-hard"] and .ask == false'
verify ses_routed solo/reviewer-p-claude-small-medium
field '.status == "independent" and .models == ["p/claude-small"]'
verify ses_routed solo/reviewer
field '.status == "no review ran"'
case="Guarded reviewer asks first"
cat >>"$cfg/solo-models" <<'MODELS'
route reviewer hard p/claude-fable#high
route reviewer normal p/claude-small#high
route reviewer normal p/claude-next#default ask
MODELS
bash "$root/opencode/install.sh" >/dev/null
route --hard
field '.ask and .overlap == [] and .consent == ["solo/reviewer-p-claude-fable-high"] and .reviewers == .consent'
route --hard --failed solo/reviewer-p-claude-fable-high
field '.reviewers == ["solo/reviewer-hard"] and .consent == [] and (.ask | not)'
echo 'fable p/opus#high' >>"$cfg/solo-models"
route --hard --failed solo/reviewer-p-claude-fable-high
field '.ask and .consent == ["solo/reviewer-hard"]'
sed -i '/^fable /d' "$cfg/solo-models"
case="Failed reviewer preferences tried in order"
first=solo/reviewer-p-claude-small-medium
second=solo/reviewer-p-claude-next-default
route --failed "$first"
field '.reviewers == ["solo/reviewer-p-claude-next-default"] and .ask and .consent == .reviewers'
route --failed "$first" --failed "$second"
field '.reviewers == ["solo/reviewer"] and (.ask | not)'
field '.candidates[0].skipped == ["p/gpt-small","p/claude-small","p/claude-small","p/claude-next"]'
route --failed "$first" --failed "$second" --failed solo/reviewer
field '.reviewers == [] and .status == "no review ran"'
sed -i 's/^opus p\/opus/opus p\/gpt-review/' "$cfg/solo-models"
bash "$root/opencode/install.sh" >/dev/null
script="$root/skills/review/scripts/editors.sh" route --failed "$first" --failed "$second"
field '.reviewers == ["solo/reviewer-claude"] and (.ask | not)'
route --failed "$first" --failed "$second" --failed solo/reviewer-claude
field '.reviewers == ["solo/reviewer"] and .ask and .overlap == ["gpt"]'
echo mixed >>file
record ses_parent
route --failed "$first"
field '(.reviewers | sort) == ["solo/reviewer-p-claude-next-default","solo/reviewer-p-gpt-small-medium"] and .ask and .consent == ["solo/reviewer-p-claude-next-default"]'
fresh missing ses_child
rm "$cfg/agents/$first.md"
sed -i 's/, claude family\././' "$cfg/agents/solo/reviewer-p-claude-small-high.md"
route
field '.reviewers == ["solo/reviewer-p-claude-next-default"] and .ask'
sed -i 's/^opus p\/gpt-review/opus p\/opus/' "$cfg/solo-models"
sed -i '/^route /d' "$cfg/solo-models"
bash "$root/opencode/install.sh" >/dev/null
case="Fallback reports its family"
verify ses_review
expect p/opus
expect claude
case="Independent review verified"
field '.status == "independent"'
case="Completed review recorded"
expected=$out
export XDG_STATE_HOME="$tmp/reviews"
log="$XDG_STATE_HOME/solo/routing-outcomes.jsonl"
: >"$XDG_CONFIG_HOME/calls"
verify ses_review_counts
[[ $(wc -l <"$XDG_CONFIG_HOME/calls") == 3 ]] || fail "recording repeated verification lookups"
[[ $out == "$expected" ]] || fail "findings changed verify output: $out"
[[ -s $log ]] || fail "missing completed review outcome"
jq -se 'length == 1 and (.[0] | .type == "review" and (has("level") | not)
  and .selected.model == "p/opus" and .actual == [{model:"p/opus",variant:"high"}]
  and .elapsed == 3 and .editor == "p/gpt-edit" and .crit == 1 and .warn == 2 and .cut == 0)' "$log" >/dev/null || fail fields
if rg -q 'private|ses_|issue|Checked' "$log"; then fail leak; fi
case="Recording failure does not block"
XDG_STATE_HOME="$log" verify ses_review_unwritable 2>"$tmp/warning"
[[ $out == "$expected" && $(wc -l <"$tmp/warning") == 1 && $(<"$tmp/warning") == *state* ]] || fail "output or warning"
case="Recording turned off"
echo 'outcomes off # private' >>"$cfg/solo-models"
: >"$XDG_CONFIG_HOME/calls"
verify ses_review_disabled
[[ $out == "$expected" && $(wc -l <"$XDG_CONFIG_HOME/calls") == 3 && $(wc -l <"$log") == 1 ]] || fail "extra lookup or write"
sed -i '/^outcomes off/d' "$cfg/solo-models"
case="Missing review variant and timing stay unknown"
verify ses_review_sparse
field '.status == "independent"'
jq -se 'last | .actual == [{model:"openrouter/~anthropic/claude-sonnet@20250929",variant:null}] and .elapsed == null' "$log" >/dev/null || fail sparse
case="Reviewer ran on another model than its agent names"
verify ses_overlap
field '.status == "not independent"'
expect gpt
case="Failed review not recorded"
before=$(<"$log")
for id in ses_failed ses_blank ses_nocheck ses_checked; do
  verify "$id"
  field '.status == "no review ran"'
done
for id in ses_foreign ses_offline; do
  verify "$id"
  field '.status == "not independent"'
done
[[ $(<"$log") == "$before" ]] || fail "recorded failed or unreadable review"
case="Unverifiable reviewer not counted as independent"
verify ses_format
field '.status == "independent"'
verify ses_named custom
field '.status == "independent"'
verify ses_namedoverlap custom
field '.status == "not independent"'
verify ses_namedblocked custom
field '.status == "no review ran"'
verify ses_named
field '.status != "independent"'
case="Family read from the agent description"
agent="$cfg/agents/solo/reviewer.md"
sed -i 's/, claude family\././' "$agent"
route
field '.ask == true'
case="Aliased editor model classified"
fresh aliased ses_alias
route
field '.reviewers == ["solo/reviewer-gpt"] and .ask == false'
case="Claude edits get a GPT reviewer"
route --hard
field '.reviewers == ["solo/reviewer-gpt-hard"] and .ask == false'
case="Mixed editors disclosed"
echo second >>file
record ses_child
route
field '(.reviewers|sort) == ["solo/reviewer","solo/reviewer-gpt"] and .ask == true'
expect p/opus
expect p/gpt-edit
case="Mixed editors not attributed"
script="$root/skills/review/scripts/editors.sh" verify ses_review_mixed
jq -se 'last | .editor == "mixed" and .cut == 1' "$log" >/dev/null || fail mixed
fresh partial ses_child
echo unrecorded >other
verify ses_review_unknown
jq -se 'last | .editor == "unknown" and .crit == 0 and .warn == 0 and .cut == 0' "$log" >/dev/null || fail unknown
case="Unmapped editor known for counts but not independence"
fresh unmapped ses_unmapped
verify ses_review_unmapped
field '.status == "not independent" and .gap and .unknown == ["file"]'
jq -se 'last | .editor == "p/vendor/other@20250929"' "$log" >/dev/null || fail unmapped
echo more >>file
record unknown
verify ses_review_gap
jq -se 'last | .editor == "unknown"' "$log" >/dev/null || fail gap
case="Unknown editor asks first"
fresh gap unknown
route
field '.ask == true'
expect file
case="Other-family reviewer unavailable"
fresh fallback ses_parent
route --failed solo/reviewer-gpt
field '.reviewers == ["solo/reviewer"] and .ask == true'
case="No distinct fallback"
cp "$agent" "$cfg/agents/solo/reviewer-gpt.md"
route --failed solo/reviewer-gpt
field '.reviewers == []'
expect 'no review ran'
