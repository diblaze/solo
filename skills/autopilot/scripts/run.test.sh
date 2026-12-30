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
#!/usr/bin/env bash
set -euo pipefail
case "$1 $2" in
  'repo view') echo "https://${HOST_TEST:-github.com}/${REPO_NAME:-example/project}" ;;
  'api repos/'*) git rev-parse main ;;
  'label list') echo "${LABEL:-type:feat}" ;;
  'pr list')
    prs='[]'
    if [[ -f $FORGE/body && ( ! -f $FORGE/closed || $* == *'--state all'* ) ]]; then
      prs='[{"number":42,"headRepositoryOwner":{"login":"example"},"headRepository":{"name":"project"},"isDraft":true}]'
      [[ ! -f $FORGE/ready ]] || prs="${prs/true/false}"
    fi
    jq -r "${@: -1}" <<<"$prs" ;;
  'pr create'|'pr edit')
    echo "$*" >>"$FORGE/log"
    while [[ $1 != --body-file ]]; do shift; done
    if [[ $2 == - ]]; then cat >"$FORGE/body"; else cp "$2" "$FORGE/body"; fi
    echo https://github.com/example/project/pull/42 ;;
  'pr view')
    [[ -z ${VIEW_FAIL:-} ]] || exit 1
    case "$*" in
      *'--json labels '*) echo type:feat; exit ;;
      *'--json url --jq'*) echo https://github.com/example/project/pull/42; exit ;;
    esac
    state=OPEN
    [[ ! -f $FORGE/closed ]] || state=CLOSED
    [[ ! -f $FORGE/ready ]] || DRAFT=false
    jq -n --arg state "$state" --arg head "$(git rev-parse HEAD)" --arg branch "$(git branch --show-current)" --rawfile body "$FORGE/body" \
      --argjson draft "${DRAFT:-true}" '{body:$body,url:"https://github.com/example/project/pull/42",number:42,
      state:$state,isDraft:$draft,headRefOid:$head,headRefName:$branch,baseRefName:"main",isCrossRepository:false}' ;;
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
reject 'draft|publish' run start main --output draft <<<"Add a search box"
reject 'output|usage' run start main --output unknown <<<"Add a search box"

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
paused 'verif|review' finish "$id"
run verify "$id" -- test -f file
run mark "$id" review independent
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

# Draft publication: exercise the actual per-commit verifier against a local origin.
body="$tmp/body.md" writes="$tmp/writes" url=https://github.com/example/project/pull/42
jq '.["example/project"] |= (.grants+=["publish"] | .limits.attempts=5 | .draft_notice="Awaiting maintainer review.")' "$tmp/original" >"$policy"
cp "$policy" "$tmp/publish"
export GIT_ALLOW_PROTOCOL=ssh:file GIT_SSH_COMMAND=ssh OFFLINE_ORIGIN="$tmp/origin"
cat >"$tmp/ssh" <<'SSH'
#!/usr/bin/env bash
if [[ $1 == -G ]]; then echo "hostname github.com"; exit; fi
cmd="${*: -1}" cmd="${cmd#git-}"
if [[ $cmd == receive-pack* ]]; then
  case ${DURING_PUSH:-} in
    replace) echo unapproved >"$PREVIEW_BODY" ;;
    ready) touch "$FORGE/ready" ;;
    pause) "$RUN_SCRIPT" pause "$RUN_ID" stop >&2 || exit 1 ;;
  esac
fi
exec git "${cmd%% *}" "$OFFLINE_ORIGIN"
SSH
chmod +x "$tmp/ssh"
git worktree add -qb feat/preflight "$tmp/preflight" main
cd "$tmp/preflight"
git remote set-url origin git@github.com:example/project.git
git remote set-url --push origin git@github.com:fork/project.git
reject 'fork|origin|repository' run start main --output draft <<<"Search"
git config --unset-all remote.origin.pushurl
jq '.["example/project"].grants=["publish"]' "$tmp/publish" >"$policy"
reject 'plan' run start main --output draft <<<"Search"
cp "$tmp/publish" "$policy"
new_run() {
  branch="feat/$1"; shift
  git worktree add -qb "$branch" "$tmp/$branch" main
  cd "$tmp/$branch"
  export FORGE="$tmp/$branch-forge"
  mkdir "$FORGE"
  id="$(run start main --output draft "$@" <<<"Add search" | sed -nE 's/^autopilot ([^:]+): running step=.*/\1/p')"
  [[ -n $id && $(run status) == *draft* ]] || fail "missing draft output"
  mkdir -p "$dir"
  cp "$tmp/tasks" "$dir/tasks.md"
  echo '## Open Questions' >"$dir/design.md"
  printf 'Status: draft\nIssue: none\n## What Changes\n- Add search\n' >"$dir/proposal.md"
  plan
  sed -i 's/\[ \] 1.1/[x] 1.1/' "$dir/tasks.md"
  git add openspec
  git commit -qm 'feat: add-search'
  head="$(git rev-parse HEAD)"
}
preview() {
  open=("$here/../../pr-ready/scripts/open-pr.sh" main --autopilot "$id" --draft --title 'feat: add-search'
    --body-file "$body" --base-id "$base" --head-id "$head")
  "${open[@]}" --dry-run >"$writes"
  if [[ ${1:-} == 55 ]]; then sed -i 's/pr edit 42/pr edit 55/' "$writes"; fi
  publish=(allow "$id" publish --base-id "$base" --head-id "$head" --body-file "$body" --writes "$writes")
}
verified() {
  run verify "$id" -- test -f file
  run mark "$id" review independent
  run body "$id" >"$body"
}
published() {
  preview "$@"
  run "${publish[@]}"
  [[ $("${open[@]}") == "$url" ]] || fail "publication"
  run mark "$id" pr "$url"
}
new_run draft
echo ready >file
git commit -qam 'feat: finish search'
head="$(git rev-parse HEAD)"
paused 'verif|check' verify "$id" -- rg -q ready file
run verify "$id" -- test -f file
echo incomplete >"$body"
preview
paused review "${publish[@]}"
paused review mark "$id" review 'not independent'
run mark "$id" review independent
paused 'draft|publish' finish "$id"
paused body "${publish[@]}"
run body "$id" >"$body"
for text in 'no (person|human)' 'Awaiting maintainer review' "$head" independent pending 'Refs example/project#7'; do
  rg -qi "$text" "$body" || fail "missing $text in draft"
done
echo "Closes example/project#7" >>"$body"
paused 'body|clos' "${publish[@]}"
run body "$id" >"$body"
paused 'base|verif' "${publish[@]/$base/$head}"
paused 'head|verif' "${publish[@]/$head/$base}"
for extra in 'gh label create type:feat' 'gh repo edit' 'gh pr edit 55'; do
  preview
  echo "$extra" >>"$writes"
  paused "$extra" "${publish[@]}"
done
preview
sed -i 's|refs/heads/feat/draft|refs/heads/feat/other|' "$writes"
paused 'write|push|branch' "${publish[@]}"
preview
sed -i 's/ --draft//' "$writes"
paused 'write|draft' "${publish[@]}"
paused 'publish|grant|draft' mark "$id" pr "$url"
preview
run "${publish[@]}"
LABEL=missing reject 'label|grant|write' "${open[@]}"
[[ ! -e $FORGE/log && -z $(git ls-remote origin "refs/heads/$branch") ]] || fail "unapproved write"
if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
git config push.followTags true
git tag -a local-only -m local
published
git config --unset push.followTags
[[ -z $(git ls-remote origin refs/tags/local-only) ]] || fail "tag published"
echo outdated >"$FORGE/body"
paused 'body|text' finish "$id"
cp "$body" "$FORGE/body"
preview 55
run body "$id" >"$body"
paused 'write|draft|pull request' "${publish[@]}"
DRAFT=false paused 'draft' finish "$id"
git commit -q --allow-empty -m 'fix: search'
paused 'head|stale|draft|verif' finish "$id"
head="$(git rev-parse HEAD)"
verified
preview 42
run "${publish[@]}"
git --git-dir="$OFFLINE_ORIGIN" update-ref "refs/heads/$branch" "$base"
git fetch -q origin
reject 'lease|branch|remote|push|stale|origin' "${open[@]}"
[[ $(git --git-dir="$OFFLINE_ORIGIN" rev-parse "$branch") == "$base" ]] || fail "overwrote unexpected commit"
git --git-dir="$OFFLINE_ORIGIN" update-ref "refs/heads/$branch" "$(git rev-parse HEAD^)"
if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
published 42
[[ $(run finish "$id") == *"$url"* ]] || fail "missing draft URL"

# A push may take long enough for the request, its file or the PR to change.
new_run interrupted
verified
preview
run "${publish[@]}"
PREVIEW_BODY="$body" DURING_PUSH=replace "${open[@]}"
[[ $(<"$body") == unapproved ]] || fail "push fixture did not run"
run body "$id" >"$body"
cmp "$body" "$FORGE/body" || fail "published a replacement body"
touch "$FORGE/closed"
echo changed >"$FORGE/body"
preview
paused 'ambiguous|history|previous|draft|pull request' "${publish[@]}"
rm "$FORGE/closed"
cp "$body" "$FORGE/body"
published 42
for event in ready pause; do
  preview 42
  run "${publish[@]}"
  DURING_PUSH="$event" RUN_SCRIPT="$here/run.sh" RUN_ID="$id" reject 'ready|draft|paused|running|stop' "${open[@]}"
  [[ $(wc -l <"$FORGE/log") == 2 ]] || fail "edited after $event"
  rm -f "$FORGE/ready"
  if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
done
git --git-dir="$OFFLINE_ORIGIN" update-ref "refs/heads/other/refs/heads/feat/suffix" "$base"
new_run suffix
verified
published
run finish "$id"

# The fake runner returns a downloaded archive and two tiny image fixtures.
runner="$tmp/build game"
export BUILDS="$tmp/builds"
cat >"$runner" <<'RUNNER'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == 'fixed arg' && $# == 3 ]]
echo "$2" >>"$BUILDS"
cd "$3"
echo fetched >game.zip
base64 -d <<<'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=' >menu.png
cp menu.png play.png
case "${BAD:-}" in
  text) echo text >menu.png ;;
  jpeg) printf '\xff\xd8\xff' >menu.png ;;
  png) head -c 16 play.png >menu.png ;;
  corrupt) { head -c 16 play.png; tail -c 12 play.png; } >menu.png ;;
  double-png) cat play.png >>menu.png ;;
  double-jpeg)
    base64 -d <<<'/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAgEBAQEBAUFBQUFBQYGBgYGBgYGBgYGBgYHBwcICAgHBwcGBgcHCAgICAkJCQgICAgJCQoKCgwMCwsODg4RERT/xABMAAEBAAAAAAAAAAAAAAAAAAAABgEBAQAAAAAAAAAAAAAAAAAABgcQAQAAAAAAAAAAAAAAAAAAAAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAQABADASIAAhEAAxEA/9oADAMBAAIRAxEAPwCLAFF/f//Z' >play.png
    cat play.png play.png >menu.png ;;
esac
jq -n --arg commit "$2" --arg zip "$(sha256sum <game.zip | cut -d' ' -f1)" \
  --arg play "$(sha256sum <play.png | cut -d' ' -f1)" \
  --arg img "$(sha256sum <menu.png | cut -d' ' -f1)" '{
    $commit,platform:"windows",checks:[{name:"launch",result:"passed"}],
    captures:[{view:"menu",file:"menu.png",sha256:$img},{view:"play",file:"play.png",sha256:$play}],
    package:{file:"game.zip",sha256:$zip,locator:"private:package",launch:"Start Game.exe"}}' |
  jq "${CHANGE:-.}" >manifest.json
case "${BAD:-}" in
  missing) rm game.zip ;;
  empty) : >game.zip ;;
  link) mv game.zip original; ln -s original game.zip ;;
  outside) cp game.zip ../escape.zip ;;
  image-link) ln -sf play.png menu.png ;;
  image-outside) cp menu.png ../escape.png ;;
  altered) echo extra >>menu.png ;;
  swap) mv "$3" "$3.old"; ln -s "$3.old" "$3" ;;
esac
RUNNER
chmod 700 "$runner"
git worktree add -qb feat/outputs "$tmp/outputs" main
cd "$tmp/outputs"
build_args=(--output build:windows --views 'menu,play')
reject 'build' run start main --output draft "${build_args[@]}" <<<"Build"
configure() {
  jq --arg path "$1" '.["example/project"] |= (.grants += ["build"] | .limits.builds=40 |
    .limits.attempts=40 | .runners.windows=[$path,"fixed arg"])' "$tmp/publish" >"$policy"
}
configure "$runner"
sed -i 's/"attempts": 40/"attempts": 1/' "$policy"
reject 'attempt|budget|publish' run start main --output draft "${build_args[@]}" <<<"Build"
configure "$runner"
reject 'windows|draft' run start main "${build_args[@]}" <<<"Build"
reject 'linux|runner' run start main --output draft --output build:linux --views menu <<<"Build"
for path in 'relative' "$PWD/runner"; do
  configure "$path"
  reject 'runner|absolute|repository' run start main --output draft "${build_args[@]}" <<<"Build"
done
configure "$runner"
new_run game "${build_args[@]}"
out="$(run status)"
[[ $out == *windows* && $out == *menu* && $out == *play* ]] || fail "$out"
verified
paused 'draft|publish' build "$id"
published
paused 'build' finish "$id"
git push -q origin --delete "$branch"
paused 'publish|origin|branch|remote' build "$id"
git push -q origin HEAD
chmod g+w "$runner"
reject 'runner|writ' run build "$id"
chmod 700 "$runner"
[[ ! -e $BUILDS && $(run status) == *'not run'* ]] || fail "untrusted or unpublished build"
if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
bad_build() {
  BAD="$1" CHANGE="${3:-.}" reject "$2" run build "$id"
  run status | rg -i "^build: .*failed.*($2)" >/dev/null || fail "missing reason: $*"
  if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
}
bad_build manifest commit '.commit="other"'
bad_build manifest platform '.platform="linux"'
bad_build manifest checks 'del(.checks)'
bad_build manifest launch '.checks=[]'
bad_build manifest launch '.checks[0].name="compile"'
bad_build manifest smoke '.checks+=[{name:"smoke",result:"failed"}]'
bad_build manifest package 'del(.package)'
bad_build manifest location 'del(.package.locator)'
bad_build manifest launch '.package.launch=" "'
bad_build manifest 'package.*match' '.package.sha256=("0"*64)'
bad_build manifest menu 'del(.captures[0])'
bad_build manifest 'menu.*match' '.captures[0].sha256=("0"*64)'
for bad in missing empty link; do bad_build "$bad" package; done
for bad in image-link text altered jpeg png corrupt double-png double-jpeg; do bad_build "$bad" menu; done
bad_build swap 'folder|directory'
bad_build outside package '.package.file="../escape.zip"'
bad_build image-outside menu '.captures[0].file="../escape.png"'
paused 'build' finish "$id"
run build "$id"
[[ $(tail -1 "$BUILDS") == "$head" && $(run status) == *passed* ]] || fail "build missing"
git commit -q --allow-empty -m 'fix: game'
head="$(git rev-parse HEAD)"
verified
rg -qi stale "$body" || fail "old build still current"
published 42
paused 'build' finish "$id"
run build "$id"
run body "$id" >"$body"
rg -qi 'build.*passed' "$body" || fail "build not in draft"
if rg -q 'private:package|Game.exe|/tmp/' "$body"; then fail "private evidence in draft"; fi
published 42
out="$(run finish "$id")"
digest="$(echo fetched | sha256sum | cut -d' ' -f1)"
[[ $out == *"$url"* && $out == *private:package* && $out == *"$digest"* && $out == *'Start Game.exe'* ]] || fail "$out"
[[ $(run finish "$id") == "$out" ]] || fail "cannot recover finished report"

# Fleet replies come from the session. Bind them to the task returned at submission.
git worktree add -qb feat/fleet-start "$tmp/fleet-start" main
cd "$tmp/fleet-start"
reject 'grant.*remote-check' run start main --output draft --output remote-check <<<"Test"
fleet_policy() {
  jq --argjson attempts "$1" '.["example/project"] |= (.grants+=["remote-check"] | .limits.attempts=$attempts |
    .remote_check={workflow:"smoke",tags:["linux"]})' "$tmp/publish" >"$policy"
}
fleet_policy 1
reject 'attempt|publish' run start main --output draft --output remote-check <<<"Test"
fleet_policy 12
reject 'draft' run start main --output remote-check <<<"Test"
new_run fleet --output remote-check
verified
paused 'draft|publish' allow "$id" remote-check
published
paused 'remote' finish "$id"
grant_remote() {
  local details
  details="$(run allow "$id" remote-check)"
  [[ $details == *"$head"* && $details == *smoke* && $details == *linux* ]] || fail "missing dispatch details: $details"
}
queue() {
  grant_remote
  run remote "$id" "$1" "$head" smoke queued
  [[ $(run status) == *"$1"* ]] || fail "lost queued task"
}
grant_remote
paused 'queued|task' remote "$id" stray "$head" smoke succeeded
queue task-1
paused task remote "$id" other "$head" smoke succeeded
queue task-2
paused 'revision|commit|head' remote "$id" task-2 "$base" smoke succeeded
queue task-3
paused 'workflow|check name' remote "$id" task-3 "$head" other succeeded
for result in failed canceled expired lost running; do
  queue "task-$result"
  reject "$result" run remote "$id" "task-$result" "$head" smoke "$result"
  run status | rg -i '^remote-check: .*(failed|not run)' >/dev/null || fail "accepted $result"
  if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
  paused remote finish "$id"
done
queue task-ok
run remote "$id" task-ok "$head" smoke succeeded
run body "$id" >"$body"
rg -qi 'remote.*passed' "$body" || fail "missing remote result"
paused 'draft|text' finish "$id"
published 42
git commit -q --allow-empty -m 'fix: search again'
head="$(git rev-parse HEAD)"
verified
rg -qi 'remote.*stale' "$body" || fail "remote result still current"
published 42
paused remote finish "$id"
queue task-new
run remote "$id" task-new "$head" smoke succeeded
run body "$id" >"$body"
published 42
run finish "$id"

fleet_policy 2
new_run limited --output remote-check
verified
published
for task in one two; do
  queue "$task"
  reject failed run remote "$id" "$task" "$head" smoke failed
  if [[ $(run status) == *': paused'* ]]; then run resume "$id"; fi
done
paused 'limit|attempt' allow "$id" remote-check

fleet_policy 6
new_run pending --output remote-check
verified
published
queue held
paused 'pending|reconcile' verify "$id" -- test -f file
queue held-again
preview 42
reject 'pending|reconcile' run "${publish[@]}"
[[ $code == 3 ]] || fail "allowed publication while waiting"
for change in '.workflow="other"' '.tags=["other"]'; do
  jq ".[\"example/project\"].remote_check |= ($change)" "$policy" >"$tmp/changed"
  cp "$tmp/changed" "$policy"
  reject 'remote|workflow|tags' run resume "$id"
  fleet_policy 6
done
run resume "$id"
grant_remote
VIEW_FAIL=1 reject 'read.*draft' run remote "$id" interrupted-queue "$head" smoke queued
[[ $code == 3 && $(run status) == *'task interrupted-queue'* ]] || fail "lost task after draft lookup failed"
run resume "$id"
grant_remote
paused 'reused' remote "$id" interrupted-queue "$head" smoke queued
queue held-final
VIEW_FAIL=1 paused 'read.*draft' remote "$id" held-final "$head" smoke succeeded
run status | rg '^remote-check: passed' >/dev/null || fail "lost pass after draft lookup failed"

fleet_policy 2
new_run moving --output remote-check
verified
published
queue moving
moved="$(git commit-tree "$base^{tree}" -p "$base" -m 'advance main')"
git push -q origin "$moved:refs/heads/main"
paused 'base|verified' remote "$id" moving "$head" smoke succeeded
run status | rg '^remote-check: passed' >/dev/null || fail "lost pass when base moved"
paused 'base|verif' finish "$id"
git --git-dir="$OFFLINE_ORIGIN" update-ref refs/heads/main "$base" "$moved"
verified
published 42
run finish "$id"

# Both results fit the initial publication and one final draft update.
jq --arg runner "$runner" '.["example/project"] |= (.grants+=["build"] | .limits.builds=1 |
  .runners.windows=[$runner,"fixed arg"])' "$policy" >"$tmp/both"
cp "$tmp/both" "$policy"
new_run combined --output remote-check "${build_args[@]}"
paused 'remote check is not run' build "$id"
verified
published
paused 'remote check is not run' build "$id"
queue task-both
run remote "$id" task-both "$head" smoke succeeded
run build "$id"
run body "$id" >"$body"
rg -qi 'remote.*passed' "$body" || fail "remote check lost after build"
rg -qi 'build.*passed' "$body" || fail "missing combined build"
published 42
run finish "$id"
echo "autopilot runs: ok"
