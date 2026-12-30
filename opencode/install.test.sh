#!/usr/bin/env bash
# Offline tests for install.sh: a temp HOME per case and a fake `opencode` on PATH that prints $CATALOG.
# Usage: bash opencode/install.test.sh
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
I="$R/opencode/install.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin"
printf '#!/usr/bin/env bash\n[ "$1" = models ] && cat "$CATALOG"\n' >"$tmp/bin/opencode"
chmod +x "$tmp/bin/opencode"
export PATH="$tmp/bin:$PATH" CATALOG="$tmp/catalog"
unset SOLO_REGION

fail() { echo "FAIL: $case: $*" >&2; exit 1; }

# background_gate <execute skill> <pr-ready skill> <verify-commits.sh as the text names it>
background_gate() {
  local case skill base='<ref>'
  for skill in "$1" "$2"; do
    [ "$skill" = "$1" ] || base='<base-id>' # what gets published is checked against the fetched base
    case="Report prepared while checking: $skill"
    rg -qi 'main session.*background.*isolated.*host completion' "$skill" || fail "untracked background check"
    rg -qi 'only draft.*in memory.*do not edit, mark work complete or publish' "$skill" || fail "unsafe overlap"
    case="No reliable background completion: $skill"
    rg -qi 'cancel and settle the whole job.*otherwise.*foreground' "$skill" || fail "missing foreground fallback"
    case="No current success: $skill"
    rg -qi 'pending, lost, cancelled, failed or stale.*stop.*current run succeeds' "$skill" || fail "missing result guard"
    [[ $(rg 'verify-commits\.sh' "$skill") == *"\`$3 $base -- bash -c '<install deps> && <check>'\`"* ]] || fail "wrong verifier path or arguments"
  done
}

# final_gate <execute skill> <pr-ready skill> <question tool> <open-pr.sh> <merge-pr.sh>, scripts as the text names them.
# Consent strings are matched whole: a wildcard inside one could be met by the next decision's text.
final_gate() {
  local case ex pr s5 s6 ask="$3" ids='--base-id <base-id> --head-id <head-id> --dry-run' fresh='the freshness check'
  ex="$(<"$1")" pr="$(<"$2")"
  s5="${pr#*$'\n## 5.'}" s6="${pr#*$'\n## 6.'}"
  s5="${s5%%$'\n## 6.'*}"
  case="History changes after verification: $1"
  [[ ${ex%%verify-commits.sh*} == *'9. Invoke '*'review <base>'*'Commit the status change'* &&
     $ex == *'verify-commits.sh'*'Report:'* ]] || fail "verify after status commit and before report"
  rg -qi 'partial turn.*final verification' "$1" || fail "partial turn bypasses verification"
  rg -qi 'before reporting.*base.*head.*required commands.*verify.*again' "$1" || fail "stale report"
  case="History changes after verification: $2"
  [[ ${pr%%verify-commits.sh*} == *'## 2.'*'Invoke '*'review <base>'*'full diff'*'--autosquash'*'fold.sh'*'commits the result alone'* &&
     $s5 == *'verify-commits.sh'*'open-pr.sh'* ]] || fail "verify after full review, regroup and fold"
  [[ ${s5%%verify-commits.sh*} == *'`git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>`'*'`<base-id>` = `git rev-parse refs/remotes/origin/<base>`'*'`<head-id>` = `git rev-parse HEAD`'* ]] \
    || fail "publication base not fetched before verification"
  rg -qi 'freshness check.*before each question and again after the yes, before each write.*fetch.*base.*`refs/remotes/origin/<base>`.*head.*required commands' "$2" || fail "missing freshness check"
  rg -qi 'discard.*approval.*reverify.*final range.*refresh.*preview' "$2" || fail "stale approval"
  case="Merge evidence incomplete: $2"
  [[ $s6 == *'PR head and base'*'required CI'*'pass'*'merge-pr.sh'*'merge / stop'* ]] || fail "merge before current CI"
  rg -qi 'mismatch.*missing.*unsuccessful.*withhold.*merge question' "$2" || fail "incomplete results allow merge"
  case="Separate decisions on verified work: $2"
  [[ $s5 == *"\`$4 <base> --title \"<type(scope): subject>\" --body-file <file> $ids\`"*'results'*"$ask: push and open / stop."* &&
     $s6 == *"\`$5 <n> $ids\`"*'results'*"$ask: merge / stop."*'run the rebase'*'verify'*'results'*'lease push'*"$ask before each lease push."* ]] \
    || fail "missing preview or separate consent"
  case="Freshness checked before and after consent: $2"
  [[ $s5 == *"$fresh, then $ask: push and open / stop. Continue only on yes: run $fresh again, then the same command with the same IDs"* ]] || fail "push and open"
  [[ $s6 == *"$fresh, then $ask: merge / stop. Continue only on yes: run $fresh again, then the same command with the same IDs"* ]] || fail "merge"
  [[ $s6 == *"$fresh, then $ask before each lease push. Continue only on yes: run $fresh again, then push exactly that ID"* ]] || fail "child lease push"
  case="Rebased child pushed by its approved ID: $2"
  [[ $s6 == *'run the rebase'*'`<child-base-id>` = `git rev-parse refs/remotes/origin/<base>`'*'`<child-head-id>` = `git rev-parse refs/heads/<child>`'*'verify'*'`git push --force-with-lease origin <child-head-id>:refs/heads/<child>`'*"$ask before each lease push"* &&
     ${s6%%'run the rebase'*} != *'git rev-parse refs/heads/<child>'* ]] || fail "ID not taken after the rebase, or not the one pushed"
}
# review_gate <review skill>: the base is read only by the full name step 1 sets, which no tag can shadow.
review_gate() {
  local case="Tag cannot replace the review base: $1" uses
  rg -qF 'with any `refs/remotes/origin/` or `origin/` prefix stripped. `git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>`, then use the full name `refs/remotes/origin/<base>` as `<ref>` in every step (no `origin` remote: `refs/heads/<base>`)' "$1" || fail "base not normalized, fetched and named in full"
  rg -qF 'with: `<ref>` as base' "$1" || fail "reviewer not given the full name"
  uses="$(rg -o -N -r '$1$2' "(?:--base|editors\.sh'? (?:record|route|verify)) ([^ \`]+)|([^ \`]+)\.\.\.HEAD" "$1" | sort -u)"
  [ "$uses" = '<ref>' ] || fail "base read by another name: $uses"
}
# base_gate <execute skill> <pr-ready skill>: every git range gets a full ref name, so no tag can shrink the diff
# that lets the small-fix lane skip the review.
base_gate() {
  local case="Tag cannot replace the base: $1" pr lane skill uses
  rg -qF "\`<ref>\` is that branch's full name, \`refs/heads/<base>\`" "$1" || fail "base not named in full"
  case="Tag cannot pick the small-fix lane: $2"
  pr="$(<"$2")" lane="${pr#*$'\n## 0.'}"
  [[ ${pr%%$'\n## 0.'*} == *'`git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>`'*'`refs/remotes/origin/<base>` as `<ref>`'* ]] || fail "base not fetched and named in full before the lane is chosen"
  [[ ${lane%%$'\n## 1.'*} == *'`git rev-list --count <ref>..HEAD`'*'`git diff --shortstat <ref>...HEAD`'* ]] || fail "lane not sized against the full ref"
  # The merge base, not the ref: re-committing on a base that moved on would revert it.
  [[ $pr == *'`git reset --soft "$(git merge-base <ref> HEAD)"`'* ]] || fail "regroup does not start at the merge base"
  for skill in "$1" "$2"; do
    case="Tag cannot replace the base: $skill"
    rg -qF 'scope = `git diff --name-only <ref>...HEAD`' "$skill" || fail "slop scope not passed"
    uses="$(rg -o -N -r '$1$2' "([^ \`]+?)\.\.\.?HEAD|(?:--autosquash|--soft|placeholders\.sh'?) ([^ \`\"*]+)" "$skill" | sort -u)"
    [ "$uses" = '<ref>' ] || fail "range read by another name: $uses"
  done
}
background_gate "$R/skills/execute/SKILL.md" "$R/skills/pr-ready/SKILL.md" '${CLAUDE_SKILL_DIR}/../plan/scripts/verify-commits.sh'
final_gate "$R/skills/execute/SKILL.md" "$R/skills/pr-ready/SKILL.md" AskUserQuestion '${CLAUDE_SKILL_DIR}/scripts/open-pr.sh' '${CLAUDE_SKILL_DIR}/scripts/merge-pr.sh'

review_gate "$R/skills/review/SKILL.md"
base_gate "$R/skills/execute/SKILL.md" "$R/skills/pr-ready/SKILL.md"

# fresh: a new empty HOME, and a catalog where provider acme lists every tier.
fresh() {
  HOME="$(mktemp -d "$tmp/h.XXXX")" XDG_CONFIG_HOME=""
  export HOME XDG_CONFIG_HOME
  C="$HOME/.config/opencode" S="$C/skills" A="$C/agents/solo"
  printf '%s\n' acme/claude-haiku-4-5 acme/claude-sonnet-4-5 acme/claude-opus-4-5 acme/claude-fable-1-0 >"$CATALOG"
}
# install <want-exit>: run the installer, its output in $out.
install() {
  local rc=0
  out="$(bash "$I" 2>&1)" || rc=$?
  [ "$rc" -eq "$1" ] || fail "exit $rc, want $1: $out"
}
has() { rg -q -- "$2" <<<"$1" || fail "missing /$2/ in: $1"; }
# model <agent>: the model line of an installed agent.
model() { rg -o -r '$1' '^model: (.*)$' "$A/$1.md" || fail "no agent $1"; }
skills=()
for d in "$R"/skills/*/; do skills+=("$(basename "$d")"); done

case="Skills installed with a solo prefix"
fresh; install 0
for s in "${skills[@]}"; do
  [ -f "$S/solo-$s/SKILL.md" ] || fail "no solo-$s"
  rg -qx "name: solo-$s" "$S/solo-$s/SKILL.md" || fail "solo-$s: name not set"
  [ ! -d "$R/skills/$s/scripts" ] || [ -n "$(ls "$S/solo-$s/scripts")" ] || fail "solo-$s: no scripts"
  has "$out" "wrote $S/solo-$s"
done
[ ! -e "$S/solo-plan/scripts/scripts.test.sh" ] || fail "test scripts installed"

case="Prompt pasted into the other host"
for f in "$R/skills/plan/references/handoff.md" "$S/solo-plan/references/handoff.md"; do
  [ -s "$f" ] || fail "missing handoff.md"
  ! rg -q '/solo:|@solo-' "$f" || fail "host command in $f"
  has "$(cat "$f")" 'Solo.*execute'
done

case="Removed skill deleted"
mkdir -p "$S/solo-old"
printf 'solo-old\n' >>"$S/.solo"
install 0
[ ! -e "$S/solo-old" ] || fail "solo-old still there"
has "$out" "removed $S/solo-old"

case="Other skills left alone"
mkdir -p "$S/mine"
echo mine >"$S/mine/SKILL.md"
printf 'mine\n../x\n' >>"$S/.solo"
install 0
[ "$(cat "$S/mine/SKILL.md")" = mine ] || fail "user skill changed"

case="Script path resolves in OpenCode"
n=0
while IFS= read -r p; do
  n=$((n + 1))
  [ -f "$p" ] || fail "installed text names a missing script: $p"
done < <(rg -o -N --no-filename '/[^[:space:]`()]*/scripts/[A-Za-z0-9_-]+\.sh' "$S"/solo-*/ -g '*.md' | sort -u)
[ "$n" -gt 0 ] || fail "no absolute script paths found"
for f in "$S"/solo-*/scripts/*.sh; do
  while IFS= read -r r; do
    [ -d "$(dirname "$f")/$r" ] || fail "$f sources a missing $r"
  done < <(rg -o -N '\.\./\.\./[a-z0-9-]+/scripts' "$f" || true)
done

case="Inline planner format resolves in OpenCode"
planner="$(rg -o -r '$1' "'([^']*/planner\.md)'" "$S/solo-plan/SKILL.md" || true)"
[[ "$planner" -ef "$A/planner.md" ]] || fail "wrong planner path: $planner"

case="Load-time read becomes a first step"
for s in execute pr-ready; do
  rg -qF 'First run `git status --short --branch || true` and read its output.' "$S/solo-$s/SKILL.md" || fail "$s: no first step"
  ! rg -q '^!`' "$S/solo-$s/SKILL.md" || fail "$s: load-time command left"
done

case="Claude-only names replaced"
left="$(rg -n -e '\$\{CLAUDE_' -e '^!`' -e 'AskUserQuestion' -e 'SendMessage' -e '\$ARGUMENTS' -e 'solo:' -g '*.md' "$S"/solo-* "$A" || true)"
[ -z "$left" ] || fail "Claude Code names left: $left"
has "$(cat "$S/solo-comments/SKILL.md")" 'the question tool'
has "$(cat "$S/solo-plan/SKILL.md")" 'subagent tool with the planner.s sessionID'
has "$(cat "$S/solo-review/SKILL.md")" "the request's arguments"
has "$(cat "$S/solo-ship/SKILL.md")" '@solo-execute'
has "$(cat "$S/solo-review/SKILL.md")" '`solo/reviewer`'

case="Install without Claude Code"
fresh
mkdir -p "$C"
printf 'haiku other/small\nsonnet other/medium\nopus other/large\n' >"$C/solo-models"
cut -d' ' -f2 "$C/solo-models" >"$CATALOG"
for cmd in claude npx; do
  printf '#!/usr/bin/env bash\necho "$0" >>"$HOME/called"\nexit 1\n' >"$tmp/bin/$cmd"
  chmod +x "$tmp/bin/$cmd"
done
install 0
[ ! -s "$HOME/called" ] || fail "unexpected command: $(cat "$HOME/called")"
for s in "${skills[@]}"; do [ -s "$S/solo-$s/SKILL.md" ] || fail "missing $s"; done
[[ $(model explorer) == other/small#* && $(model implementer) == other/medium#* &&
   $(model planner) == other/large#* && $(model reviewer) == other/large#* ]] || fail "wrong model mapping"
[ -s "$C/plugins/solo-commit-guard.js" ] || fail "missing guard"
cli='(^|[;&|(])\s*((if|!|then|else|do|exec|command|env|[A-Za-z_]\w*=\S*|timeout\s+\S+|npx(\s+-y)?)\s+)*claude(\s|;|$)|@anthropic-ai/claude-code'
cli+="|\\b(spawn|exec(File)?)(Sync)?\\s*\\(\\s*['\"]claude['\"\\s]"
for call in 'if claude --version; then' 'timeout 60 claude -p' 'npx -y claude --help' \
            'if ! claude --version; then' 'FOO=1 claude -p' 'do claude -p' 'else claude -p' \
            'spawn("claude", args)' "execFileSync('claude', args)" 'execSync("claude --version")' "exec('claude -p')"; do
  has "$call" "$cli"
done
! rg -n "$cli" <<< $'family="claude"\n(claude|gpt)\nspawn("claude-agent", args)\nexec("claude/model")\n.claude/CLAUDE.md' || fail "matched a family or path"
! rg -n -g '*.sh' -g '*.js' "$cli" "$C" || fail "CLI required at runtime"

case="Claude Code-only step left out"
map="$S/solo-map/SKILL.md"
has "$(cat "$map")" 'Leave `CLAUDE.md`, `.claude/CLAUDE.md` and `CLAUDE.local.md` alone'
! rg -ni 'delete.*CLAUDE|CLAUDE.*delete|instructionFiles:|loading note' "$map" || fail "Claude file deletion or loading instructions"
has "$(cat "$map")" 'Never map `agents/`, `commands/` or `output-styles/`.*`check-map.sh` refuses'
has "$(cat "$map")" 'check-map\.sh.*must pass'
has "$(cat "$S/solo-execute/SKILL.md")" 'OpenCode only: for a failed check.*--failed'
git init -q "$tmp/plugin"
mkdir -p "$tmp/plugin/.claude-plugin" "$tmp/plugin/agents"
echo '{}' >"$tmp/plugin/.claude-plugin/plugin.json"
touch "$tmp/plugin/agents/AGENTS.md"
out="$(cd "$tmp/plugin" && bash "$S/solo-map/scripts/check-map.sh" 2>&1)" && fail "mapped plugin definitions"
has "$out" 'agents/AGENTS.md: Claude Code reads'
! rg -n 'claude plugin' "$C" || fail "Claude CLI in installed tree"
! rg -n 'Claude Code' -g '*.md' -g '!**/solo-map/**' "$C" || fail "Claude-only instructions"

case="OpenCode map warns before replacing fallback instructions"
has "$(cat "$map")" 'approval question.*CLAUDE\.md.*AGENTS\.md.*precedence'
has "$(cat "$map")" '^Report:.*CLAUDE\.md.*precedence'
has "$(sed -n '/^## 2\. Confirm/,/^## 3\. Write/p' "$S/solo-standard/SKILL.md")" 'CLAUDE\.md.*AGENTS\.md.*precedence'

case="Raised dispatch names its agent"
! rg 'on sonnet by default|opus when dispatched with that override' "$A"/implementer*.md || fail "stale override advice"
for id in implementer-hard implementer-opus implementer-fable; do
  has "$(cat "$S/solo-execute/SKILL.md")" "solo/$id"
done
has "$(cat "$S/solo-plan/SKILL.md")" 'solo/planner-fable` only on that yes'
has "$(cat "$S/solo-review/SKILL.md")" 'dispatch.*--hard.*solo/reviewer-hard.*fallback'
has "$(cat "$S/solo-review/SKILL.md")" 'For a named reviewer use only that agent'
! rg -n -g '*.md' 'effort: "|model: "(opus|fable)"' "$C" || fail "Claude dispatch parameters"

case="Plan printed before the question in OpenCode"
gate="$(rg '^5\. Gate:' "$S/solo-plan/SKILL.md")"
[[ $gate == *'in chat'*'absolute change path'*'WSL_DISTRO_NAME'*'3-line summary'*'requirement names per capability'*'## Open Questions'*'PR split'*'the question tool'* ]] ||
  fail "full plan must precede the question"
[[ $gate == *'one-line question'*'approve / revise / drop'*'change path'*'`description`'*'Revise →'*'validate-change.sh'*'in chat'*'ask again'*'Nothing else edits until then.'* ]] ||
  fail "missing path, consent or revised plan"
has "$(cat "$S/solo-ship/SKILL.md")" 'approve / revise / drop.*summary in chat'
! rg -n 'preview' "$S"/solo-{plan,ship}/SKILL.md || fail "unsupported option preview"

case="Commit guard plugin installed"
fresh; install 0
cmp -s "$R/opencode/plugins/solo-commit-guard.js" "$C/plugins/solo-commit-guard.js" || fail "plugin not copied"
[ -f "$C/plugins/../skills/solo-execute/scripts/commit-guard.sh" ] || fail "guard not where the plugin looks"
rg -qx 'solo-commit-guard.js' "$S/.solo" || fail "plugin not in the manifest"
has "$out" "wrote $C/plugins/solo-commit-guard.js"
echo old >"$C/plugins/solo-old.js"
echo mine >"$C/plugins/mine.js"
printf 'solo-old.js\n' >>"$S/.solo"
install 0
[ ! -e "$C/plugins/solo-old.js" ] && [ -f "$C/plugins/mine.js" ] || fail "plugins dir not kept in step with the clone"

case="Same-name plugin not replaced"
fresh
mkdir -p "$C/plugins"
echo mine >"$C/plugins/solo-commit-guard.js"
install 1
has "$out" "$C/plugins/solo-commit-guard.js"
[ "$(cat "$C/plugins/solo-commit-guard.js")" = mine ] || fail "user's plugin replaced"
[ ! -e "$A" ] || fail "agents written after a refusal"
rm "$C/plugins/solo-commit-guard.js"
install 0

case="Agent per role"
for want in "explorer haiku medium" "implementer sonnet medium" "planner opus high" "reviewer opus high"; do
  read -r role tier effort <<<"$want"
  f="$A/$role.md"
  [ "$(model "$role")" = "acme/claude-$tier-4-5#$effort" ] || fail "$role: $(model "$role")"
  rg -qx 'mode: subagent' "$f" || fail "$role: not a subagent"
  d="$(rg -m1 '^description: ' "$R/agents/$role.md")"
  [[ "$(rg -m1 '^description: ' "$f")" == "${d:0:40}"* ]] || fail "$role: description not kept"
  last="$(tail -1 "$R/agents/$role.md")"
  [ "$(tail -1 "$f")" = "${last//solo:/solo-}" ] || fail "$role: prompt not kept"
  has "$out" "wrote $f"
done

case="Raised and larger-tier copies"
[ "$(model implementer-hard)" = "acme/claude-sonnet-4-5#high" ] || fail "implementer-hard: $(model implementer-hard)"
[ "$(model implementer-opus)" = "acme/claude-opus-4-5#high" ] || fail "implementer-opus: $(model implementer-opus)"
[ "$(model implementer-fable)" = "acme/claude-fable-1-0#high" ] || fail "implementer-fable: $(model implementer-fable)"
[ "$(model reviewer-hard)" = "acme/claude-opus-4-5#xhigh" ] || fail "reviewer-hard: $(model reviewer-hard)"
[ "$(model planner-fable)" = "acme/claude-fable-1-0#high" ] || fail "planner-fable: $(model planner-fable)"
[ ! -e "$A/explorer-hard.md" ] || fail "explorer got a raised copy"

case="Read-only role cannot edit"
deny="$(printf 'permissions:\n  - action: edit\n    resource: "*"\n    effect: deny')"
for a in explorer reviewer reviewer-hard; do [[ "$(cat "$A/$a.md")" == *"$deny"* ]] || fail "$a can edit"; done
for a in implementer planner; do ! rg -q '^permissions:' "$A/$a.md" || fail "$a cannot edit"; done

case="Tier mapped by the user"
fresh
mkdir -p "$C"
printf '# large tier\nopus other/big-1\n' >"$C/solo-models"
install 0
for a in planner reviewer implementer-opus; do [[ "$(model "$a")" == other/big-1#* ]] || fail "$a: $(model "$a")"; done

case="Variant pinned by the user"
fresh
mkdir -p "$C"
printf 'haiku acme/claude-haiku-4-5#high\nopus other/big-1#max\n' >"$C/solo-models"
install 0
[ "$(model explorer)" = "acme/claude-haiku-4-5#high" ] || fail "explorer: $(model explorer)"
for a in planner reviewer reviewer-hard implementer-opus; do [ "$(model "$a")" = "other/big-1#max" ] || fail "$a: $(model "$a")"; done
[ "$(model implementer)" = "acme/claude-sonnet-4-5#medium" ] || fail "unpinned tier changed: $(model implementer)"
echo 'opus other/big-1#' >"$C/solo-models"
install 1
has "$out" 'opus other/big-1#: '

case="Default variant pinned"
printf 'opus other/big-1#default\n' >"$C/solo-models"
install 0
for a in planner reviewer reviewer-hard; do [ "$(model "$a")" = "other/big-1" ] || fail "#default kept a variant on $a: $(model "$a")"; done
[ "$(model implementer)" = "acme/claude-sonnet-4-5#medium" ] || fail "unpinned tier changed: $(model implementer)"

case="Tier picked from the catalog"
fresh
printf '%s\n' acme/eu.claude-haiku-4-10 acme/us.claude-haiku-4-9 >>"$CATALOG"
install 0
[ "$(model explorer)" = "acme/eu.claude-haiku-4-10#medium" ] || fail "explorer: $(model explorer)"
has "$out" 'haiku: acme/eu\.claude-haiku-4-10'

case="Region variant picked by preference"
fresh
mkdir -p "$C"
printf '%s\n' acme/eu.claude-opus-4-9 acme/global.claude-opus-4-9 acme/us.claude-opus-4-9 >>"$CATALOG"
echo 'region eu' >"$C/solo-models"
install 0
[ "$(model planner)" = "acme/eu.claude-opus-4-9#high" ] || fail "planner: $(model planner)"
rm "$C/solo-models"
SOLO_REGION=global install 0
[ "$(model planner)" = "acme/global.claude-opus-4-9#high" ] || fail "planner with SOLO_REGION: $(model planner)"

case="Region preference applied before the newest"
fresh
printf '%s\n' acme/eu.claude-opus-4-8 acme/us.claude-opus-5 >>"$CATALOG"
SOLO_REGION=eu install 0
[ "$(model planner)" = "acme/eu.claude-opus-4-8#high" ] || fail "planner: $(model planner)"
SOLO_REGION=apac install 1
has "$out" 'no opus model for region apac'
has "$out" 'acme/eu\.claude-opus-4-8'
has "$out" 'acme/us\.claude-opus-5'
has "$out" "opus <provider/model>"
# A provider without region prefixes ignores the preference.
fresh
SOLO_REGION=eu install 0
[ "$(model planner)" = "acme/claude-opus-4-5#high" ] || fail "planner without regions: $(model planner)"

case="Region variants refused without a preference"
fresh
printf '%s\n' acme/eu.claude-opus-4-9 acme/global.claude-opus-4-9 acme/us.claude-opus-4-9 >>"$CATALOG"
install 1
has "$out" 'acme/eu\.claude-opus-4-9 acme/global\.claude-opus-4-9 acme/us\.claude-opus-4-9'
has "$out" "region <prefix>"
has "$out" "opus <provider/model>"
[ ! -e "$A" ] || fail "agents written after a refusal"
mkdir -p "$C"
echo 'region apac' >"$C/solo-models"
install 1
has "$out" 'no opus model for region apac'

case="Tier found at two providers refused"
fresh
printf '%s\n' other/eu.claude-sonnet-4-5 >>"$CATALOG"
install 1
has "$out" 'acme/claude-sonnet-4-5'
has "$out" 'other/eu\.claude-sonnet-4-5'
has "$out" "sonnet <provider/model>"
[ ! -e "$A" ] || fail "agents written after a refusal"

case="Required tier missing refused"
fresh; install 0
before="$(cd "$C" && find skills agents -type f -exec cksum {} + | sort)"
printf '%s\n' acme/claude-haiku-4-5 acme/claude-sonnet-4-5 >"$CATALOG"
install 1
has "$out" 'no model for tier opus'
[ "$(cd "$C" && find skills agents -type f -exec cksum {} + | sort)" = "$before" ] || fail "earlier install changed"

case="Optional tier skipped"
fresh
printf '%s\n' acme/claude-haiku-4-5 acme/claude-sonnet-4-5 acme/claude-opus-4-5 >"$CATALOG"
install 0
for a in implementer-fable planner-fable; do
  [ ! -e "$A/$a.md" ] || fail "$a installed without a model"
  has "$out" "skipped solo/$a: no model for fable"
done
[ -f "$A/implementer-opus.md" ] || fail "implementer-opus missing"

case="Optional tier at several providers skipped"
fresh
mkdir -p "$C"
printf 'haiku acme/claude-haiku-4-5\nsonnet acme/claude-sonnet-4-5\nopus acme/claude-opus-4-5\nregion eu\n' >"$C/solo-models"
printf '%s\n' other/claude-fable-1-0 >>"$CATALOG"
install 0
for a in implementer-fable planner-fable; do
  [ ! -e "$A/$a.md" ] || fail "$a picked among several providers"
  has "$out" "skipped solo/$a: no model for fable"
done
has "$out" 'acme/claude-fable-1-0 other/claude-fable-1-0'
has "$out" "fable <provider/model>"
[ -f "$A/planner.md" ] && [ -f "$A/implementer-opus.md" ] || fail "the rest not installed"
printf '%s\n' acme/claude-haiku-4-5 acme/claude-sonnet-4-5 acme/claude-opus-4-5 acme/us.claude-fable-1-1 >"$CATALOG"
install 0
[ ! -e "$A/planner-fable.md" ] || fail "planner-fable picked outside the named region"
has "$out" 'no fable model for region eu'
has "$out" "fable <provider/model>"

case="Old shell refused"
fresh
rc=0
out="$(bash -c 'enable -n mapfile; . "$0"' "$I" 2>&1)" || rc=$?
[ "$rc" -eq 127 ] || fail "exit $rc, want 127: $out"
has "$out" '4\.4'
[ ! -e "$C" ] || fail "config dir touched on an old shell"

case="Missing jq warned"
fresh
mkdir -p "$tmp/nojq"
IFS=: read -ra dirs <<<"$PATH"
for d in "${dirs[@]}"; do ln -s "$d"/* "$tmp/nojq/" 2>/dev/null || true; done
rm -f "$tmp/nojq/jq"
PATH="$tmp/nojq" install 0
has "$out" 'warning: jq is not on PATH'
install 0
! rg -q 'jq is not on PATH' <<<"$out" || fail "warned with jq on PATH"

case="Same-name skill not replaced"
fresh
mkdir -p "$S/solo-review"
echo mine >"$S/solo-review/SKILL.md"
install 1
has "$out" "$S/solo-review"
[ "$(cat "$S/solo-review/SKILL.md")" = mine ] || fail "user's solo-review replaced"
[ ! -e "$A" ] || fail "agents written after a refusal"
rm -r "$S/solo-review"
install 0
mkdir -p "$S/solo-mine"
echo mine >"$S/solo-mine/SKILL.md"
install 0
[ "$(cat "$S/solo-mine/SKILL.md")" = mine ] || fail "unlisted solo-mine touched"

case="User agent in agents/solo kept"
fresh
mkdir -p "$A"
echo mine >"$A/mine.md"
install 0
[ "$(cat "$A/mine.md")" = mine ] || fail "user agent removed"
printf 'solo/old.md\n' >>"$S/.solo"
echo old >"$A/old.md"
install 0
[ ! -e "$A/old.md" ] || fail "agent from an earlier install not removed"
has "$out" "removed $A/old.md"
[ "$(cat "$A/mine.md")" = mine ] || fail "user agent removed on rerun"

case="Same-name agent not replaced"
fresh
mkdir -p "$A"
echo mine >"$A/reviewer.md"
install 1
has "$out" "$A/reviewer.md"
[ "$(cat "$A/reviewer.md")" = mine ] || fail "user's reviewer replaced"

case="Manifest that is not a regular file refused"
for kind in dir dangling device; do
  fresh
  mkdir -p "$S"
  case "$kind" in
    dir) mkdir "$S/.solo" ;;
    dangling) ln -s "$HOME/nowhere" "$S/.solo" ;;
    device) ln -s /dev/null "$S/.solo" ;;
  esac
  install 1
  has "$out" "$S/\.solo"
  [ ! -e "$S/solo-plan" ] && [ ! -e "$A" ] || fail "$kind: installed with a broken manifest"
  [ ! -e "$HOME/nowhere" ] || fail "$kind: wrote through the link"
done

case="Interrupted install leaves its paths owned"
fresh
mkdir -p "$tmp/failmv"
real_mv="$(command -v mv)"
# A mv that fails on the third move into the skills directory, as an interrupted swap would.
cat >"$tmp/failmv/mv" <<EOF
#!/usr/bin/env bash
case "\${*: -1}" in
  "\$MV_TRAP"*) n=\$((\$(cat "\$MV_COUNT" 2>/dev/null || echo 0) + 1)); echo "\$n" >"\$MV_COUNT"; [ "\$n" -lt 3 ] || exit 1 ;;
esac
exec "$real_mv" "\$@"
EOF
chmod +x "$tmp/failmv/mv"
MV_TRAP="$S/solo-" MV_COUNT="$HOME/mv-count" PATH="$tmp/failmv:$PATH" install 1
[ -n "$(ls -d "$S"/solo-* 2>/dev/null)" ] || fail "interruption came before any skill moved"
install 0
[ -f "$S/solo-plan/SKILL.md" ] || fail "rerun did not finish the install"

case="Spaced config path quoted"
fresh
export XDG_CONFIG_HOME="$HOME/my config"
S="$XDG_CONFIG_HOME/opencode/skills"
install 0
background_gate "$S/solo-execute/SKILL.md" "$S/solo-pr-ready/SKILL.md" "'$S/solo-plan/scripts/verify-commits.sh'"
final_gate "$S/solo-execute/SKILL.md" "$S/solo-pr-ready/SKILL.md" 'the question tool' "'$S/solo-pr-ready/scripts/open-pr.sh'" "'$S/solo-pr-ready/scripts/merge-pr.sh'"
review_gate "$S/solo-review/SKILL.md"
base_gate "$S/solo-execute/SKILL.md" "$S/solo-pr-ready/SKILL.md"
cmp "$R/skills/plan/scripts/verify-commits.sh" "$S/solo-plan/scripts/verify-commits.sh"
span="$(rg -o -N "\`'[^\`]*/review-md\.sh' --base <ref>\`" "$S/solo-review/SKILL.md" | head -1 || true)"
[ -n "$span" ] || fail "review-md.sh command not quoted: $(rg -n 'review-md' "$S/solo-review/SKILL.md")"
span="${span//\`/}"
eval "set -- ${span//<ref>/origin/main}"
[ "$#" -eq 3 ] && [ -f "$1" ] && [ "$2" = --base ] && [ "$3" = origin/main ] || fail "argument boundaries: $# [$*]"
n=0
while IFS= read -r p; do
  n=$((n + 1))
  [ -f "$p" ] || fail "quoted path names a missing script: $p"
done < <(rg -o -N --no-filename -r '$1' "'(/[^']*/scripts/[A-Za-z0-9_-]+\.sh)'" "$S"/solo-*/ -g '*.md' | sort -u)
[ "$n" -gt 0 ] || fail "no quoted script paths found"

case="Family copies built"
fresh
mkdir -p "$C"
printf 'gpt.opus other/gpt-9\nclaude.opus acme/claude-opus-4-6\n' >"$C/solo-models"
install 0
[ "$(model reviewer-gpt)" = "other/gpt-9#high" ] || fail "reviewer-gpt: $(model reviewer-gpt)"
[ "$(model reviewer-gpt-hard)" = "other/gpt-9#xhigh" ] || fail "reviewer-gpt-hard: $(model reviewer-gpt-hard)"
[ "$(model reviewer-claude)" = "acme/claude-opus-4-6#high" ] || fail "reviewer-claude: $(model reviewer-claude)"
[ "$(model reviewer-claude-hard)" = "acme/claude-opus-4-6#xhigh" ] || fail "reviewer-claude-hard: $(model reviewer-claude-hard)"
rg -q '^permissions:' "$A/reviewer-gpt.md" || fail "reviewer-gpt can edit"
echo 'opus other/gpt-9' >"$C/solo-models"
install 0
[ "$(model reviewer)" = "other/gpt-9#high" ] || fail "reviewer: $(model reviewer)"
[ "$(model reviewer-claude)" = "acme/claude-opus-4-5#high" ] || fail "claude copy not picked from the catalog"

case="Family copy same as the default skipped"
for a in reviewer-gpt reviewer-gpt-hard; do [ ! -e "$A/$a.md" ] || fail "$a written on the default reviewer's model"; done
has "$out" 'skipped solo/reviewer-gpt and solo/reviewer-gpt-hard: same model as solo/reviewer'
fresh; install 0
for a in reviewer-claude reviewer-claude-hard; do [ ! -e "$A/$a.md" ] || fail "$a written on the default reviewer's model"; done
has "$out" 'skipped solo/reviewer-claude and solo/reviewer-claude-hard: same model as solo/reviewer'

case="Family pick at several providers skipped"
fresh
mkdir -p "$C"
echo 'opus other/gpt-9' >"$C/solo-models"
printf '%s\n' other/claude-opus-4-5 >>"$CATALOG"
install 0
for a in reviewer-claude reviewer-claude-hard; do [ ! -e "$A/$a.md" ] || fail "$a picked among several providers"; done
has "$out" 'acme/claude-opus-4-5 other/claude-opus-4-5'
has "$out" "claude.opus <provider/model>"
has "$out" 'skipped solo/reviewer-claude and solo/reviewer-claude-hard'
[ -f "$A/reviewer.md" ] || fail "default reviewer not installed"

case="Family pick takes the named region"
fresh
mkdir -p "$C"
printf 'opus other/gpt-9\nregion eu\n' >"$C/solo-models"
printf '%s\n' acme/eu.claude-opus-4-8 acme/us.claude-opus-5 >>"$CATALOG"
install 0
[ "$(model reviewer-claude)" = "acme/eu.claude-opus-4-8#high" ] || fail "reviewer-claude: $(model reviewer-claude)"
printf 'opus other/gpt-9\nregion apac\n' >"$C/solo-models"
install 0
for a in reviewer-claude reviewer-claude-hard; do [ ! -e "$A/$a.md" ] || fail "$a picked outside the named region"; done
has "$out" 'no opus model for region apac'
has "$out" "claude.opus <provider/model>"

case="Family named in the description"
fresh
mkdir -p "$C"
printf 'opus other/big-1\nclaude.opus other/big-1\ngpt.opus other/gpt-9\n' >"$C/solo-models"
install 0
desc() { rg -m1 '^description: ' "$A/$1.md"; }
has "$(desc reviewer)" 'Runs on other/big-1, claude family\.$'
has "$(desc reviewer-gpt)" 'Runs on other/gpt-9, gpt family\.$'
has "$(desc explorer)" 'Runs on acme/claude-haiku-4-5, claude family\.$'
[ ! -e "$A/reviewer-claude.md" ] || fail "reviewer-claude written on the default reviewer's model"
echo 'opus other/big-1' >"$C/solo-models"
install 0
has "$(desc reviewer)" 'Runs on other/big-1\.$'
has "$(desc reviewer-claude)" 'Runs on acme/claude-opus-4-5, claude family\.$'

case="Family without a model skipped"
fresh; install 0
for a in reviewer-gpt reviewer-gpt-hard; do [ ! -e "$A/$a.md" ] || fail "$a installed without a gpt model"; done
has "$out" 'skipped solo/reviewer-gpt and solo/reviewer-gpt-hard: no gpt model for opus'
[ -f "$A/reviewer.md" ] && [ -f "$A/reviewer-hard.md" ] || fail "the rest not installed"

case="Agent named in skill text installed"
fresh
mkdir -p "$C"
printf 'gpt.opus other/gpt-9\nclaude.opus acme/claude-opus-4-6\n' >"$C/solo-models"
install 0
named="$(rg -o -N --no-filename '`solo/[a-z-]+`' "$S"/solo-*/SKILL.md | tr -d '`' | sort -u)"
[ -n "$named" ] || fail "no agent named in skill text"
for a in $named; do [ -f "$C/agents/$a.md" ] || fail "skill text names $a, which is not installed"; done
rg -qxF 'solo/planner-fable' <<<"$named" || fail "planner-fable not named"

case="Agent built for a route"
fresh
mkdir -p "$C"
printf 'region eu\nsonnet acme/claude-sonnet-4-5\nclaude.small other/Tiny.1#high\n' >"$C/base"
cp "$C/base" "$C/solo-models"
echo 'route implementer light other/gpt-mini#low' >>"$C/solo-models"
echo 'route explorer ui-test other/Tiny.1#default ask' >>"$C/solo-models"
install 0
has "$(desc implementer-other-gpt-mini-low)" 'Runs on other/gpt-mini, gpt family\.$'
[ "$(model implementer-other-gpt-mini-low)" = other/gpt-mini#low ] || fail "wrong variant"
has "$out" "wrote $A/implementer-other-gpt-mini-low.md"
cmp <(sed '/^description: /d; /^model: /d' "$A/implementer.md") \
    <(sed '/^description: /d; /^model: /d' "$A/implementer-other-gpt-mini-low.md") || fail "role changed"
has "$(desc explorer-other-tiny-1-default)" 'Runs on other/Tiny\.1, claude family\.$'
[ "$(model explorer-other-tiny-1-default)" = other/Tiny.1 ] || fail "default kept a variant"
[[ "$(cat "$A/explorer-other-tiny-1-default.md")" == *"$deny"* ]] || fail "routed explorer can edit"

case="Route reuses a matching agent"
before="$(rg '^solo/' "$S/.solo")"
printf 'route implementer normal other/gpt-mini#low\nroute implementer hard acme/claude-sonnet-4-5#high\n' >>"$C/solo-models"
install 0
[ "$(rg '^solo/' "$S/.solo")" = "$before" ] || fail "duplicate agent"

case="Malformed route refused"
before="$(cd "$C" && find skills agents plugins -type f -exec cksum {} + | sort)"
for bad in 'unknown normal p/m#low' 'planner normal p/m' 'planner normal p/m#low ask extra' \
           'explorer Ui p/m#low' 'reviewer light p/m#low' 'implementer heavy p/m#low typo'; do
  printf '# preferences\nroute %s\n' "$bad" >"$C/solo-models"
  install 1
  has "$out" "route $bad"
  [ "$(cd "$C" && find skills agents plugins -type f -exec cksum {} + | sort)" = "$before" ] || fail "earlier install changed"
done

case="Route name collision refused"
printf 'route planner normal p/a.b#high\nroute planner heavy p/a-b#high' >"$C/solo-models"
install 1
has "$out" 'p/a\.b#high'
has "$out" 'p/a-b#high'
[ "$(cd "$C" && find skills agents plugins -type f -exec cksum {} + | sort)" = "$before" ] || fail "earlier install changed"

case="Install without routes unchanged"
cp "$C/base" "$C/solo-models"
install 0
expected="$(printf 'solo/%s.md\n' explorer implementer{,-hard,-opus,-fable} planner{,-fable} reviewer{,-hard} | sort)"
[ "$(rg '^solo/' "$S/.solo" | sort)" = "$expected" ] || fail "agent list changed"
[ ! -e "$A/implementer-other-gpt-mini-low.md" ] && [ ! -e "$A/explorer-other-tiny-1-default.md" ] || fail "stale route"

echo "install.test.sh: ok"
