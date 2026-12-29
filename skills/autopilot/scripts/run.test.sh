#!/usr/bin/env bash
set -euo pipefail
unset GH_REPO GH_HOST CDPATH
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" PATH="$tmp:$PATH"
mkdir -p "$XDG_CONFIG_HOME/solo"
policy="$XDG_CONFIG_HOME/solo/autopilot.json"
echo '{"example/project":{"base":"main","grants":["plan"],"limits":{"minutes":20,"attempts":2,"dispatches":2}}}' >"$policy"
chmod 600 "$policy"
cp "$policy" "$tmp/original"
export ISSUES="$tmp/issues"
cat >"$tmp/gh" <<'STUB'
#!/bin/sh
case "$1 $2" in
  'repo view') case "$*" in *'--json url'*) echo "https://${HOST_TEST:-github.com}/${REPO_NAME:-example/project}";; *) echo "${REPO_NAME:-example/project}";; esac ;;
  'issue create')
    echo "${GH_REPO:-unset}" >>"$ISSUES"
    [ -z "${LOST:-}" ] || exit 1
    echo "https://github.com/example/project/issues/7" ;;
  *) exit 2 ;;
esac
STUB
printf '%s\n' '#!/bin/sh' 'if [ "$1" = --version ]; then echo 2.1.1; else exit "${INVALID:-0}"; fi' >"$tmp/openspec"
chmod +x "$tmp/gh" "$tmp/openspec"
git init -q --bare -b main "$tmp/origin"
git init -q -b main "$tmp/repo"
cd "$tmp/repo"
git config user.email t@example.test
git config user.name t
git remote add origin "$tmp/origin"
echo base >file
git add file
git commit -qm base
git push -q origin main
base="$(git rev-parse HEAD)"
fail() { echo "FAIL: $*" >&2; exit 1; }
run() { bash "$here/run.sh" "$@"; }
start() { run start main <<<"Add a search box"; }
reject() {
  local reason="$1"; shift
  code=0
  out="$("$@" 2>&1)" || code=$?
  (( code != 0 )) || fail "allowed $*"
  rg -qi "$reason" <<<"$out" || fail "expected $reason for $*: $out"
}
paused() {
  local reason="$1"; shift
  reject "$reason" run "$@"
  [[ $code == 3 ]] || fail "$*: $code: $out"
  run status "$id" | rg "autopilot $id: paused step=" >/dev/null || fail "not paused: $*"
  run resume "$id" >/dev/null
}

# Start on an unfit checkout refused
reject 'base branch|main' start
git worktree add -q --detach "$tmp/detached"
(cd "$tmp/detached" && reject detached start)
git worktree add -qb feat/first "$tmp/feature" main
cd "$tmp/feature"
echo edited >>file
reject 'changed|clean' start
git restore file
touch untracked
reject 'clean|untracked' start
rm untracked
git branch -m master
reject master start
git branch -m feat/first
reject 'base|trunk' run start trunk <<<"Search"
git commit -q --allow-empty -m ahead
reject 'ahead|beyond|commit' start
git reset -q --hard "$base"
git push -q origin HEAD
reject 'origin|remote' start
git push -q origin --delete feat/first
reject usage run start main --output draft <<<"Add a search box"

# Run started under a valid policy; a fresh process can recover the run.
out="$(start)" || fail "cannot start a valid run"
id="$(sed -nE 's/^autopilot ([^:]+): running step=.*/\1/p' <<<"$out")"
[[ -n $id ]] || fail "$out"
out="$(run status)"
[[ $out == *"$id"* && $out == *"$base"* && $out == *"outputs:"* && $out == *"Add a search box"* ]] || fail "$out"
reject "$id" start
(cd "$tmp/repo" && reject 'feat/first' run status "$id")
git branch -m feat/other
reject 'feat/first' run spend "$id" dispatch
git branch -m feat/first
run pause "$id" "needs a decision"
reject "$id" start
reject 'paused' run spend "$id" dispatch
unrelated="$(git commit-tree 'HEAD^{tree}' -m unrelated)"
git reset -q --hard "$unrelated"
reject 'revision|history|ancestor|base' run resume "$id"
git reset -q --hard "$base"
run resume "$id"
paused 'merge' allow "$id" merge
paused 'plan' finish "$id"
REPO_NAME=other/project reject 'repository|project' run spend "$id" dispatch
if [[ $(run status) == *": paused"* ]]; then run resume "$id"; fi
echo ' ' >>"$policy"
paused 'policy changed' spend "$id" dispatch
cp "$tmp/original" "$policy"
paused 'policy changed' spend "$id" dispatch

# Advance the clock before the dispatch limit, and keep it advanced across resume.
printf '#!/bin/sh\necho %s\n' "$(( $(date +%s) + 3600 ))" >"$tmp/date"
chmod +x "$tmp/date"
reject deadline run spend "$id" dispatch
[[ $code == 3 && $out == *expired* ]] || fail "$out"
run resume "$id" | rg ': running ' >/dev/null || fail "resume did not renew deadline"
rm "$tmp/date"

# A dispatch survives a pause. The third one exceeds the budget.
run spend "$id" dispatch
run pause "$id" "wait"
run resume "$id"
run spend "$id" dispatch
paused 'dispatch' spend "$id" dispatch

dir=openspec/changes/add-search
mkdir -p "$dir"
printf 'Status: draft\nIssue: none\n## What Changes\n- Add search\n' >"$dir/proposal.md"
printf '## Open Questions\n' >"$dir/design.md"
mkdir -p "$tmp/other/$dir"
export CDPATH="$tmp/other"
printf '## 1. Code\n- [ ] 1.1 Build\n## 2. Accept [user]\n- [ ] 2.1 Review\n' >"$dir/tasks.md"
cp "$dir/tasks.md" "$tmp/tasks"
plan() { run allow "$id" plan add-search; }
INVALID=1 paused 'valid' allow "$id" plan add-search
echo '- Which fields?' >>"$dir/design.md"
paused 'open question' allow "$id" plan add-search
printf '## Open Questions\n' >"$dir/design.md"
echo '## 3. More (PR 2, ~100 lines)' >>"$dir/tasks.md"
paused 'pull request|stack' allow "$id" plan add-search
head -2 "$tmp/tasks" >"$dir/tasks.md"
paused 'user' allow "$id" plan add-search
cp "$tmp/tasks" "$dir/tasks.md"
[[ ! -e $ISSUES ]] || fail "issue before plan grant"
plan
rg -qx 'Issue: example/project#7' "$dir/proposal.md" || fail "issue missing"
run check "$id" add-search
out="$(run status)"
[[ $out == *"step=plan"* && $out == *"1 plan attempt"* && $out == *"0 agent dispatch"* ]] || fail "$out"
paused 'commit' finish "$id"
echo '- Which fields?' >>"$dir/design.md"
paused 'open question' allow "$id" plan add-search
printf '## Open Questions\n' >"$dir/design.md"
paused 'approval' check "$id" add-search
plan
[[ $(cat "$ISSUES") == github.com/example/project ]] || fail "wrong issue target or duplicate"
echo 'skip_specs: true' >"$dir/.openspec.yaml"
reject 'plan.*changed' run check "$id" add-search
rm "$dir/.openspec.yaml"
run resume "$id"
paused 'approval' finish "$id"
paused 'attempt' allow "$id" plan add-search
# Raise the limit with user consent and reapprove.
sed -i 's/"attempts":2/"attempts":3/' "$policy"
run pause "$id" limits
run resume "$id"
plan
sed -i 's/\[ \] 1.1/[x] 1.1/' "$dir/tasks.md"
rg -qF '[x] 1.1' "$dir/tasks.md" || fail "task not ticked"
git add openspec
git commit -qm plan
touch untracked
paused 'changed|clean|untracked' finish "$id"
rm untracked
HOST_TEST=enterprise.example reject 'host|repository' run check "$id" add-search
run resume "$id"
echo dirty >>file
paused 'changed|clean' finish "$id"
git restore file
REPO_NAME=other/project reject 'repository|project' run finish "$id"
if [[ $(run status) == *": paused"* ]]; then run resume "$id"; fi
run finish "$id" | rg "autopilot $id: finished step=" >/dev/null || fail "finish"
reject finished run resume "$id"
sed 's/"attempts":2/"attempts":3/' "$tmp/original" | cmp - "$policy"
cp "$tmp/original" "$policy"

# A lost issue response must never produce an automatic retry.
git worktree add -qb feat/lost "$tmp/lost" main
cd "$tmp/lost"
id="$(start | sed -nE 's/^autopilot ([^:]+): running step=.*/\1/p')"
mkdir -p "$dir"
cp "$tmp/tasks" "$dir/tasks.md"
echo '## Open Questions' >"$dir/design.md"
printf 'Status: draft\nIssue: none\n## What Changes\n- Add search\n' >"$dir/proposal.md"
LOST=1 reject 'issue' plan
reject 'reconcile.*issue' run resume "$id"
reject 'issue' plan
sed -i 's/Issue: none/Issue: example\/project#8/' "$dir/proposal.md"
run resume "$id"
plan
run check "$id" add-search
[[ $(wc -l <"$ISSUES") == 2 ]] || fail "issue retried after lost response"
cmp "$policy" "$tmp/original"
[[ $(stat -c %a "$policy") == 600 ]] || fail "policy mode changed"
echo "autopilot runs: ok"
