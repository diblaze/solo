#!/usr/bin/env bash
# Offline test for open-pr.sh: a local bare repo as origin and a stub `gh` on PATH.
set -euo pipefail
# Throwaway repos below must not inherit a caller's repo (git rebase --exec exports GIT_DIR).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/open-pr.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat >"$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$GH_LOG"
pr_json() { printf '{"number":%s,"headRepository":{"name":"r"},"headRepositoryOwner":{"login":"%s"}}' "$1" "$2"; }
case "$1 $2" in
  "label list") [ -z "${STUB_LABELS:-}" ] || echo "$STUB_LABELS" ;;
  # STUB_LATE runs after the checks, just before the push.
  "pr list") [ -z "${STUB_LATE:-}" ] || eval "$STUB_LATE"
             if [[ "$*" == *--base* ]]; then [ -z "${STUB_CHILDREN:-}" ] || echo "$STUB_CHILDREN"
             # STUB_PRS: the open PRs as JSON; STUB_PR: just the number of one from o/r. The script's own filter runs.
             else prs="[]"; [ -z "${STUB_PR:-}" ] || prs="[$(pr_json "$STUB_PR" o)]"
               jq -r "${@: -1}" <<<"${STUB_PRS:-$prs}"; fi ;;
  "pr view") if [[ "$*" == *"--json labels"* ]]; then [ -z "${STUB_PR_LABELS:-}" ] || echo "$STUB_PR_LABELS"
             elif [[ "$*" == *"--json state"* ]]; then echo "$STUB_PR_VIEW"
               [[ "$*" != *isCrossRepository* ]] || echo "${STUB_CROSS-false}"; cat "$STUB_LIVE_HEAD"
             # Like gh: a numeric argument is a PR number, also when a branch has that name.
             elif [[ "$3" =~ ^[0-9]+$ ]]; then echo "https://example.test/pr/$3"
             else echo "https://example.test/pr/1"; fi ;;
  # Like gh: without --head it can push the current branch on its own. It creates PR 1 and prints its URL,
  # also when it then fails to set the label or assignee (STUB_CREATE_FAIL).
  "pr create") [[ "$*" == *" --head "* ]] || git push -q -f origin HEAD
               echo "${STUB_CREATE_OUT-https://example.test/pr/1}"
               [ -z "${STUB_CREATE_FAIL:-}" ] || { echo "pull request update failed" >&2; exit 1; } ;;
  # Like gh: without a repository argument it ignores GH_REPO and picks one from the remotes (o/r). me/r and
  # org/r are forks of o/r, old/r is a former name of it.
  "repo view") [[ "$*" != *nameWithOwner* ]] || { echo "$STUB_REPO"; exit; }
               org=false parent=null slug="${3#github.test/}"
               case "$slug" in --* | old/r) slug=o/r ;; org/r) org=true ;; esac
               case "$slug" in me/r | org/r) parent='{"name":"r","owner":{"login":"o"}}' ;; esac
               jq -r "${@: -1}" <<<"{\"url\":\"https://github.test/$slug\",\"isInOrganization\":$org,\"parent\":$parent}" ;;
  # The merge moves origin's base to STUB_MERGE_SHA (when set); STUB_MERGE_FAIL makes it fail.
  # Like GitHub: a required head that is not the live one is refused, without one any head merges.
  "pr merge") [ -z "${STUB_MERGE_FAIL:-}" ] || exit 1
              [[ "$*" != *--match-head-commit* || "$*" == *"--match-head-commit $(cat "$STUB_LIVE_HEAD")" ]] || { echo "head changed" >&2; exit 1; }
              [ -z "${STUB_MERGE_SHA:-}" ] || git --git-dir="$STUB_REMOTE" update-ref refs/heads/main "$STUB_MERGE_SHA" ;;
  # The base read is the last check before the writes; STUB_SWAP_HEAD is pushed to the PR right after it.
  # Without STUB_BASE_ID it is the branch in the push repo; an empty one is unreadable.
  "api repos/"*) id="${STUB_BASE_ID-$(git --git-dir="$STUB_REMOTE" rev-parse -q --verify "refs/heads/${2#*/git/ref/heads/}")}"
                 [ -n "$id" ] || exit 1; echo "$id"
                 [ -z "${STUB_SWAP_HEAD:-}" ] || echo "$STUB_SWAP_HEAD" >"$STUB_LIVE_HEAD" ;;
  # The branch delete removes the head ref; STUB_DELETE_FAIL makes it fail.
  "api -X") [ -z "${STUB_DELETE_FAIL:-}" ] || exit 1
            git --git-dir="$STUB_REMOTE" update-ref -d "refs/heads/$STUB_HEAD" 2>/dev/null || true ;;
esac
EOF
# Carries every SSH URL to the local bare repo, so origin can have a GitHub URL. -G resolves the alias "work".
# STUB_SSH_FAIL: the git command it refuses, naming the user and host as ssh does.
cat >"$tmp/bin/ssh" <<'EOF'
#!/usr/bin/env bash
[ "$1" != -G ] || { echo "hostname ${2/#work/github.test}"; exit; }
cmd="${*: -1}" cmd="${cmd%% *}"
[ "$cmd" != "${STUB_SSH_FAIL:-}" ] || { echo "${*: -2:1}: Permission denied (publickey)." >&2; exit 255; }
exec git "${cmd#git-}" "$STUB_REMOTE"
EOF
chmod +x "$tmp/bin/gh" "$tmp/bin/ssh"
unset GH_REPO GH_HOST
# No other transport: a push to an https URL that should have been refused must not reach the network.
export GIT_ALLOW_PROTOCOL=ssh:file GIT_SSH_COMMAND=ssh PATH="$tmp/bin:$PATH" GH_LOG="$tmp/gh.log" STUB_REMOTE="$tmp/remote" STUB_LIVE_HEAD="$tmp/live-head"

git init -q --bare "$tmp/remote"
git init -q -b main "$tmp/repo"
cd "$tmp/repo"
git config user.email t@example.test
git config user.name t
git config commit.gpgsign false
git remote add origin git@github.test:o/r.git
git commit -q --allow-empty -m "chore: init"
git push -q origin main

body="$tmp/body.md"
n=0
fail() { echo "FAIL [$name]: $*" >&2; exit 1; }
case_() { # case_ <name> <subject>...: fresh branch off main with one empty commit per subject
  name="$1"; shift
  n=$((n + 1)); branch="b$n"
  git checkout -q main
  git checkout -q -b "$branch"
  for s in "$@"; do git commit -q --allow-empty -m "$s"; done
  : >"$GH_LOG"
  unset STUB_LABELS STUB_PR STUB_PRS STUB_PR_LABELS STUB_LATE STUB_CREATE_OUT STUB_CREATE_FAIL STUB_BASE_ID STUB_SSH_FAIL GH_REPO
  git config --unset-all remote.origin.pushurl || true
  echo "body" >"$body"
}
assert_log() { rg -q -- "$1" "$GH_LOG" || fail "log lacks /$1/: $(cat "$GH_LOG")"; }
refute_log() { ! rg -q -- "$1" "$GH_LOG" || fail "log has /$1/: $(cat "$GH_LOG")"; }
on_remote() { git --git-dir="$tmp/remote" rev-parse -q --verify "refs/heads/$branch" >/dev/null; } # where a push lands
# approve <base>: ids = the flags for the base on origin and the checked-out commit, as verified and approved now.
approve() { ids=(--base-id "$(git ls-remote origin "refs/heads/$1" | cut -f1)" --head-id "$(git rev-parse HEAD)"); }
run() { approve "$1"; out="$("$script" "$@" "${ids[@]}" 2>"$tmp/err")" || fail "exit $?: $(cat "$tmp/err")"; }
fails_raw() { local want="$1"; shift; set +e; "$script" "$@" >/dev/null 2>"$tmp/err"; rc=$?; set -e
  [ "$rc" -eq "$want" ] || fail "exit $rc, want $want: $(cat "$tmp/err")"; }
fails() { approve "$2"; fails_raw "$@" "${ids[@]}"; }
labels() { rg -o -- '--label \S+' "$GH_LOG" | wc -l; }

# Label from commit subjects
case_ "Feature commit present" "docs(spec): fold x" "fix(a): b" "feat(a)!: c"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create .*--label type:feat'; [ "$(labels)" -eq 1 ] || fail "labels: $(labels)"

case_ "Fix without feature" "fix(a): b" "docs: c"
export STUB_LABELS=type:bug
run main --title t --body-file "$body"
assert_log 'pr create .*--label type:bug'; [ "$(labels)" -eq 1 ] || fail "labels: $(labels)"

case_ "Neither feature nor fix" "docs(spec): fold x" "chore: y"
export STUB_LABELS=type:chore
run main --title t --body-file "$body"
assert_log 'pr create .*--label type:chore'; [ "$(labels)" -eq 1 ] || fail "labels: $(labels)"

# New PR, label handling, existing PR
case_ "New PR assigned" "feat: a"
export STUB_LABELS=type:feat
run main --title "feat: a" --body-file "$body"
[ "$(git rev-parse "origin/$branch")" = "$(git rev-parse HEAD)" ] || fail "branch not pushed"
[ "$(git rev-parse --abbrev-ref '@{u}')" = "origin/$branch" ] || fail "no upstream"
assert_log "pr create --base main --head $branch --title feat: a --body-file $body --label type:feat --assignee @me"
[ "$out" = "https://example.test/pr/1" ] || fail "url: $out"
refute_log 'pr create .*--draft'

case_ "New pull request opened as a draft" "feat: a"
export STUB_LABELS=type:feat
run main --draft --title t --body-file "$body" --dry-run
[[ $out == *"gh pr create "*"--draft"* ]] || fail "draft preview: $out"
refute_log 'pr create'; ! on_remote || fail "preview pushed"
run main --draft --title t --body-file "$body"
assert_log 'pr create .*--draft'
assert_log 'pr create .*--label type:feat .*--assignee @me'
on_remote || fail "draft branch missing"

case_ "Draft update refused once marked ready" "feat: a"
export STUB_PRS='[{"number":42,"headRepository":{"name":"r"},"headRepositoryOwner":{"login":"o"},"isDraft":false}]'
fails 1 main --draft --title t --body-file "$body"
rg -q '42' "$tmp/err" || fail "missing PR number"
refute_log 'label create|pr (create|edit)'; ! on_remote || fail "pushed to ready PR"
assert_log 'pr list .*isDraft'
STUB_PRS="$(jq -c '[(.[0] | .number=41 | .isDraft=true), .[0]]' <<<"$STUB_PRS")"
fails 1 main --draft --title t --body-file "$body"
refute_log 'label create|pr (create|edit)'; ! on_remote || fail "ambiguous branch pushed"
STUB_PRS="$(jq -c '.[1:]' <<<"$STUB_PRS")"
STUB_PRS="${STUB_PRS/false/true}"
run main --draft --title t --body-file "$body"
assert_log 'pr edit 42 '
refute_log 'pr create|pr edit .*--draft'

case_ "Label absent in repository" "feat: a"
run main --title t --body-file "$body"
assert_log 'label create type:feat --color 0052CC'
[ "$(rg -n 'label create' "$GH_LOG" | cut -d: -f1)" -lt "$(rg -n 'pr create' "$GH_LOG" | cut -d: -f1)" ] || fail "label not created before PR"

case_ "Label already present" "chore: a"
export STUB_LABELS=type:chore
run main --title t --body-file "$body"
refute_log 'label create'

case_ "Existing open PR" "fix: a"
git push -q -u origin HEAD
git commit -q --amend --allow-empty -m "fix: b" # rewritten history: only a lease push updates the remote
export STUB_LABELS=type:bug STUB_PR=7 STUB_PR_LABELS=type:feat
run main --title "fix: a" --body-file "$body"
assert_log "pr edit 7 --base main --title fix: a --body-file $body --add-label type:bug --remove-label type:feat --add-assignee @me"
refute_log 'pr create'
[ "$(git rev-parse "origin/$branch")" = "$(git rev-parse HEAD)" ] || fail "remote not updated"
[ "$out" = "https://example.test/pr/7" ] || fail "url: $out"

case_ "Numeric branch prints its own PR" "feat: a"
branch=123; git checkout -q -b "$branch"
export STUB_LABELS=type:feat
run main --title t --body-file "$body" --dry-run
[[ "$out" == *"gh pr create --base main --head 123 "* && "$out" != *https://* ]] || fail "stdout: $out"
refute_log 'pr create'; ! on_remote || fail "pushed"
run main --title t --body-file "$body"
[ "$out" = "https://example.test/pr/1" ] || fail "url of a new PR: $out"
[ "$(git ls-remote origin refs/heads/123 | cut -f1)" = "$(git rev-parse HEAD)" ] || fail "approved head not pushed"
export STUB_PR=7
run main --title t --body-file "$body"
[ "$out" = "https://example.test/pr/7" ] || fail "url of an updated PR: $out"

# Head repository: origin can be a fork of the repository gh opens the PR in (o/r).
pr_of() { printf '{"number":%s,"headRepository":{"name":"%s"},"headRepositoryOwner":{"login":"%s"}}' "$1" "${3-r}" "$2"; }
others() { pr_of 4 stranger; echo ',{"number":5,"headRepository":null,"headRepositoryOwner":null},'; pr_of 6 me r2; }
case_ "PR from a user's fork" "feat: a"
git config remote.origin.pushurl git@work:me/r.git
export STUB_LABELS=type:feat STUB_BASE_ID STUB_PRS
STUB_BASE_ID="$(git rev-parse main)" STUB_PRS="[$(others),$(pr_of 8 o)]"
run main --title t --body-file "$body"
assert_log "^pr create --base main --head me:$branch "; refute_log '^pr edit'
[ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" = "$(git rev-parse HEAD)" ] || fail "approved head not pushed"
STUB_PRS="[$(others),$(pr_of 8 o),$(pr_of 7 me)]"; : >"$GH_LOG"
run main --title t --body-file "$body"
assert_log '^pr edit 7 --base main '; refute_log '^pr create'
[ "$out" = "https://example.test/pr/7" ] || fail "url: $out"

case_ "Another repository's PR for the same branch name is left alone" "feat: a"
export STUB_LABELS=type:feat STUB_PRS; STUB_PRS="[$(others),$(pr_of 7 me)]"
run main --title t --body-file "$body"
assert_log "^pr create --base main --head $branch "; refute_log '^pr edit'

case_ "Same repository under any URL form" "feat: a"
export STUB_LABELS=type:feat
for url in git@github.test:o/r git@work:O/R.git ssh://git@github.test:22/o/r.git https://github.test/o/r/ https://user:s3cret@github.test:443/o/r.git git@github.test:old/r.git; do
  git config remote.origin.pushurl "$url"; : >"$GH_LOG"
  run main --title t --body-file "$body" --dry-run
  [[ "$out" == *"gh pr create --base main --head $branch "* ]] || fail "$url: stdout: $out"
  ! rg -q 's3cret' "$GH_LOG" "$tmp/err" && [[ "$out" != *s3cret* ]] || fail "password leaked"
done

# refused_head <text>: refused with that text before any write, and no URL password shown or sent.
refused_head() {
  local d
  for d in --dry-run ""; do
    : >"$GH_LOG"; fails 1 main --title t --body-file "$body" $d
    rg -qF -- "$1" "$tmp/err" || fail "$1: stderr: $(cat "$tmp/err")"
    refute_log '^(pr|label) '; ! on_remote || fail "$1: pushed"
    ! rg -q 's3cret' "$GH_LOG" "$tmp/err" || fail "$1: password leaked"
  done
}
case_ "Unsupported head repository refused" "feat: a"
export STUB_BASE_ID STUB_PR=7; STUB_BASE_ID="$(git rev-parse main)"
for v in "https://user:s3cret@github.test/org/r.git=github.test/org/r, an organization's fork" \
  "git@github.test:me/other.git=github.test/me/other, which is not github.test/o/r or a fork of it" \
  "https://user:s3cret@gitlab.test/o/r.git=gitlab.test/o/r, but gh opens the PR in github.test/o/r" \
  "git@gitlab.test:o/r.git=gitlab.test/o/r, but" \
  "https://user:s3cret@github.test/r.git=push URL names no" "$tmp/remote=push URL names no" \
  "https://user:s3cret@git_hub?.test/o/r.git=push URL names no"; do
  git config remote.origin.pushurl "${v%%=*}"; refused_head "${v#*=}"
done
git config remote.origin.pushurl git@github.test:o/r.git # fine on its own, but git pushes to every URL
git config --add remote.origin.pushurl https://user:s3cret@github.test/x/r.git; refused_head "more than one push URL"
git config --unset-all remote.origin.pushurl
export GH_REPO=x/r; refused_head "github.test/o/r, which is not github.test/x/r"; unset GH_REPO

case_ "Fork PR refused when the target base is not the approved one" "feat: a"
git config remote.origin.pushurl https://user:s3cret@github.test/me/r.git
export STUB_PR=7 STUB_BASE_ID; STUB_BASE_ID="$(git rev-parse HEAD)"
refused_head "main is $STUB_BASE_ID in github.test/o/r, not the approved $(git rev-parse main)"
STUB_BASE_ID=""; refused_head "cannot read main from github.test/o/r"

case_ "Base fetched from a fork is checked where the PR opens" "feat: a"
git clone -q --bare "$tmp/remote" "$tmp/fork"
moved="$(git commit-tree -p main -m "chore: fork only" 'main^{tree}')"
git push -q "$tmp/fork" "$moved:refs/heads/main"
git remote set-url origin "$tmp/fork"; git config remote.origin.pushurl git@github.test:o/r.git
refused_head "main is $(git rev-parse main) in github.test/o/r, not the approved $moved"
git push -q "$tmp/fork" +main:refs/heads/main; export STUB_LABELS=type:feat # in sync again
run main --title t --body-file "$body"
assert_log "^pr create --base main --head $branch "; on_remote || fail "not pushed"
git remote set-url origin git@github.test:o/r.git

case_ "Failed fetch or push shows no password" "feat: a"
export STUB_LABELS=type:feat STUB_SSH_FAIL; approve main
git remote set-url origin ssh://user:s3cret@github.test/o/r.git
for STUB_SSH_FAIL in git-upload-pack git-receive-pack; do
  set +e; "$script" main --title t --body-file "$body" "${ids[@]}" >/dev/null 2>"$tmp/err"; rc=$?; set -e
  [ "$rc" -ne 0 ] && rg -qF '***@github.test: Permission denied' "$tmp/err" || fail "$STUB_SSH_FAIL: exit $rc: $(cat "$tmp/err")"
  ! rg -q 's3cret' "$GH_LOG" "$tmp/err" || fail "$STUB_SSH_FAIL: password leaked"; refute_log '^pr create'
done
git remote set-url origin git@github.test:o/r.git

case_ "One URL from a chatty create" "feat: a"
export STUB_LABELS=type:feat STUB_CREATE_OUT=$'Warning: 1 uncommitted change\n\nhttps://example.test/pr/1'
run main --title t --body-file "$body"
[ "$out" = "https://example.test/pr/1" ] || fail "stdout: $out"

case_ "Failed create is not reported as opened" "feat: a"
export STUB_LABELS=type:feat STUB_CREATE_FAIL=1
approve main
for want in 'pull request update failed' 'no PR URL'; do
  set +e; out="$("$script" main --title t --body-file "$body" "${ids[@]}" 2>"$tmp/err")"; rc=$?; set -e
  [ "$rc" -ne 0 ] && [ -z "$out" ] && rg -qF "$want" "$tmp/err" || fail "$want: exit $rc: $out: $(cat "$tmp/err")"
  unset STUB_CREATE_FAIL; export STUB_CREATE_OUT="" # then: it succeeds without printing a URL
done

case_ "Lease push refuses a foreign remote update" "fix: a"
git push -q -u origin HEAD
git clone -q "$tmp/remote" "$tmp/other" && git -C "$tmp/other" checkout -q "$branch"
git -C "$tmp/other" -c user.email=o@example.test -c user.name=o commit -q --allow-empty -m "fix: foreign"
git -C "$tmp/other" push -q origin "$branch"; rm -rf "$tmp/other"
git commit -q --amend --allow-empty -m "fix: b"
export STUB_LABELS=type:bug STUB_PR=7
approve main
set +e; "$script" main --title t --body-file "$body" "${ids[@]}" >/dev/null 2>"$tmp/err"; rc=$?; set -e
[ "$rc" -ne 0 ] || fail "plain force push overwrote a foreign commit"
[ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" != "$(git rev-parse HEAD)" ] || fail "remote overwritten"

# Closes check
archived() { # archived <issue-line>: commit an archived proposal on the branch
  mkdir -p openspec/changes/archive/2026-01-01-x
  printf '# x\nStatus: done\n%s\n' "$1" >openspec/changes/archive/2026-01-01-x/proposal.md
  git add openspec && git commit -q -m "docs(spec): fold x"
}
case_ "Body missing Closes" "feat: a"
archived "Issue: o/r#12"
export STUB_LABELS=type:feat
fails 1 main --title t --body-file "$body"
rg -qF 'Closes o/r#12' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
refute_log 'pr '; ! on_remote || fail "pushed"

case_ "Body carries Closes" "feat: a"
archived "Issue: o/r#12"
export STUB_LABELS=type:feat
echo "Closes o/r#12" >"$body"
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Closes of another issue does not count" "feat: a"
archived "Issue: o/r#1"
export STUB_LABELS=type:feat
echo "Closes o/r#12" >"$body"
fails 1 main --title t --body-file "$body"
rg -qF 'Closes o/r#1' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"

case_ "Run from a subdirectory" "feat: a"
archived "Issue: o/r#12"
export STUB_LABELS=type:feat
(cd openspec && fails 1 main --title t --body-file "$body")
rg -qF 'Closes o/r#12' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
refute_log 'pr '

case_ "Malformed Issue line refused" "feat: a"
archived "Issue: #12"
unset STUB_LABELS
echo "Closes #12" >"$body"
fails 1 main --title t --body-file "$body"
rg -qF 'Issue' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
refute_log 'pr '; refute_log 'label create'; ! on_remote || fail "pushed"

case_ "Archived change without issue" "feat: a"
archived "Issue: none"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

# Preconditions
case_ "On the base branch"
git checkout -q main
fails 1 main --title t --body-file "$body"
rg -q 'main' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
[ ! -s "$GH_LOG" ] || fail "gh called"

case_ "No commits ahead"
fails 1 main --title t --body-file "$body"
[ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"

case_ "Dirty working tree" "feat: a"
echo a >tracked && git add tracked && git commit -q -m "feat: tracked"
echo b >>tracked # unstaged
fails 1 main --title t --body-file "$body"
rg -q 'not clean' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
[ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"
git add tracked # staged
fails 1 main --title t --body-file "$body"
rg -q 'not clean' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
[ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"
git reset -q --hard

case_ "Untracked file allowed" "feat: a"
touch untracked
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'
! git ls-tree -r --name-only "origin/$branch" | rg -qx untracked || fail "untracked file pushed"
rm untracked

case_ "Missing title or body" "feat: a"
fails 2 main --body-file "$body"
rg -q 'usage:' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
fails 2 main --title t
rg -q 'usage:' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
[ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"

# Dry run
case_ "Dry run on a new branch" "feat: a"
out="$("$script" main --title t --body-file "$body" --dry-run)" || fail "exit $?"
[[ "$out" == *"pr create"*"--label type:feat --assignee @me"* ]] || fail "stdout: $out"
[[ "$out" == *"git push"*" origin $(git rev-parse HEAD):refs/heads/$branch"* ]] || fail "push not pinned: $out"
refute_log 'pr create'; refute_log 'label create'; ! on_remote || fail "pushed"
run main --title t --body-file "$body" --dry-run
refute_log 'pr create'; refute_log 'label create'; ! on_remote || fail "pushed"

# Approved revision
case_ "Write without approved IDs refused" "feat: a"
approve main
for miss in "" "${ids[*]:0:2}" "${ids[*]:2}" "--base-id main ${ids[*]:2}" "${ids[*]:0:2} --head-id ${ids[3]:0:12}"; do
  # shellcheck disable=SC2086
  fails_raw 2 main --title t --body-file "$body" $miss
  rg -q 'usage:' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
  [ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"
done

case_ "Base moved after approval refused" "feat: a"
git push -q origin main:refs/heads/rel
approve rel
moved="$(git commit-tree -p main -m "feat: moved" 'main^{tree}')"
git push -q origin "$moved:refs/heads/rel"
export STUB_PR=7
for shadow in "" origin/rel; do # Git reads the short name origin/rel as a tag first: one at the approved base must not hide the move
  [ -z "$shadow" ] || git tag "$shadow" "${ids[1]}"
  for d in --dry-run ""; do
    fails_raw 1 rel --title t --body-file "$body" "${ids[@]}" $d
    rg -qF "origin/rel is now $moved, not the approved ${ids[1]}; verify" "$tmp/err" || fail "tag '$shadow' $d: stderr: $(cat "$tmp/err")"
    [ ! -s "$GH_LOG" ] || fail "gh called: $(cat "$GH_LOG")"; ! on_remote || fail "pushed"
  done
done
run rel --title t --body-file "$body"
assert_log 'pr edit 7 --base rel '
git tag -d origin/rel >/dev/null

case_ "Tag named like the branch does not redirect the push" "feat: a"
git tag "$branch"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
[ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" = "$(git rev-parse HEAD)" ] || fail "not on its branch: $(git ls-remote origin)"
assert_log "^pr create --base main --head $branch "
git tag -d "$branch" >/dev/null

case_ "Head changed after approval refused" "feat: a"
approve main
git commit -q --amend --allow-empty -m "feat: b"
export STUB_PR=7
for d in --dry-run ""; do
  fails_raw 1 main --title t --body-file "$body" "${ids[@]}" $d
  rg -qF "$(git rev-parse HEAD)" "$tmp/err" && rg -q 'verify' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
  [ ! -s "$GH_LOG" ] || fail "gh called: $(cat "$GH_LOG")"; ! on_remote || fail "pushed"
done

for late in "" "git checkout -q -b late; "; do
  case_ "Only the approved revision is pushed (${late:-same branch})" "feat: a"
  export STUB_LABELS=type:feat STUB_LATE="${late}git commit -q --allow-empty -m 'feat: late'"
  approved="$(git rev-parse HEAD)"
  run main --title t --body-file "$body"
  [ "$(git rev-parse HEAD)" != "$approved" ] || fail "checkout did not move"
  [ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" = "$approved" ] || fail "pushed an unapproved commit"
  ! git ls-remote --exit-code origin refs/heads/late >/dev/null || fail "pushed another branch"
  [ "$(git rev-parse --abbrev-ref "$branch@{u}")" = "origin/$branch" ] || fail "no upstream"
  assert_log "^pr create .*--head $branch "; [ "$out" = "https://example.test/pr/1" ] || fail "url: $out"
done

case_ "Detached checkout refused" "feat: a"
git checkout -q --detach
fails 1 main --title t --body-file "$body"
rg -q 'detached' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
[ ! -s "$GH_LOG" ] || fail "gh called"
! git ls-remote --exit-code origin refs/heads/HEAD >/dev/null || fail "pushed a branch named HEAD"

# Fixups and markers; the marker is split so this file carries none.
marker="ponytail"":"
for p in fixup squash amend; do
  case_ "Fixup commit refused ($p)" "feat(a): b" "$p! feat(a): b"
  for d in "" --dry-run; do
    fails 1 main --title t --body-file "$body" $d
    rg -qF "$p! feat(a): b" "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
    [ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"
  done
done

case_ "Ponytail marker refused" "feat: a"
mkdir -p src && echo "x = 1  # $marker one pass, page when slow" >src/a.py
git add src && git commit -q -m "feat: a.py"
for d in "" --dry-run; do
  fails 1 main --title t --body-file "$body" $d
  rg -qF 'src/a.py' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
  [ ! -s "$GH_LOG" ] || fail "gh called"; ! on_remote || fail "pushed"
done

case_ "Marker mentioned in prose opens" "feat: a"
echo "Deliberate ceilings get a \`# $marker <ceiling>\` comment." >doc.md
git add doc.md && git commit -q -m "docs: doc.md"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

for line in "x();//$marker one pass" "x=1#$marker one pass"; do
  case_ "Marker right after code refused (${line:0:4})" "feat: a"
  mkdir -p src && echo "$line" >src/a.js
  git add src && git commit -q -m "feat: a.js"
  fails 1 main --title t --body-file "$body" --dry-run
  rg -qF 'src/a.js' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
done

case_ "Marker inside a code span opens" "feat: a"
echo "Write \`x = 1  # $marker <ceiling>\` or \`y();//$marker z\` for a ceiling." >doc.md
git add doc.md && git commit -q -m "docs: doc.md"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Marker inside a double-backtick span opens" "feat: a"
echo "Write \`\`x = 1  # $marker a\`b\`\` or \`\` y(); // $marker z \`\` for a ceiling." >doc.md
git add doc.md && git commit -q -m "docs: doc.md"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Markdown heading naming the marker opens" "feat: a"
printf '## %s markers\n\n### %s ceilings\n' "$marker" "$marker" >doc.md
git add doc.md && git commit -q -m "docs: doc.md"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

for line in "x = 1  \`\`a\`\` # $marker one pass" "## $marker one pass"; do
  case_ "Marker after a span or as a shell comment refused (${line:0:4})" "feat: a"
  mkdir -p src && echo "$line" >src/a.sh
  git add src && git commit -q -m "feat: a.sh"
  fails 1 main --title t --body-file "$body" --dry-run
  rg -qF 'src/a.sh' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
done

# Size limit
lines() { # lines <n> <path>: write and commit n lines at path
  mkdir -p "$(dirname "$2")"; seq "$1" >"$2"
  git add -- "$2" && git commit -q -m "feat: $2"
}
case_ "Oversized PR refused" "feat: a"
lines 801 src/a.txt
export STUB_LABELS=type:feat
for d in "" --dry-run; do
  fails 1 main --title t --body-file "$body" ${d:+"$d"}
  rg -q '801' "$tmp/err" && rg -q '800' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
  refute_log 'pr '; refute_log 'label create'; ! on_remote || fail "pushed"
done

case_ "Oversize reason lets it open" "feat: a"
lines 801 src/a.txt
export STUB_LABELS=type:feat
printf 'body\nOversize: one schema migration\n' >"$body"
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Oversize line without a reason refused" "feat: a"
lines 801 src/a.txt
export STUB_LABELS=type:feat
for o in 'Oversize:' 'Oversize:   '; do
  printf 'body\n%s\n' "$o" >"$body"
  fails 1 main --title t --body-file "$body"
  rg -q '801' "$tmp/err" && rg -q '800' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
  refute_log 'pr '; ! on_remote || fail "pushed"
done

case_ "PR at the limit opens" "feat: a"
lines 800 src/a.txt
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Generated and plan files not counted" "feat: a"
lines 100 src/a.txt
echo 'gen/** linguist-generated' >.gitattributes
git add .gitattributes && git commit -q -m "chore: attributes"
lines 1000 openspec/changes/x/notes.md
lines 1000 uv.lock
lines 1000 gen/out.txt
{ printf '\0'; seq 1000; } >blob.bin
git add blob.bin && git commit -q -m "feat: blob"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'; [ ! -s "$tmp/err" ] || fail "stderr: $(cat "$tmp/err")"

case_ "Generated and lock files under a quoted path not counted" "feat: a"
echo '*.gen linguist-generated' >.gitattributes
git add .gitattributes && git commit -q -m "chore: attributes"
lines 1000 "dïr x/out.gen"
lines 1000 "dïr x/yarn.lock"
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Renamed generated file not counted" "feat: a"
echo 'gen/** linguist-generated' >.gitattributes
git add .gitattributes && git commit -q -m "chore: attributes"
lines 3000 src/big.txt
git push -q -u origin HEAD
parent="$branch" branch="$branch-child"
git checkout -q -b "$branch"
mkdir gen && git mv src/big.txt gen/big.txt
{ seq 1000 | sed 's/^/x/'; seq 1001 3000; } >gen/big.txt
git add gen && git commit -q -m "feat: generate"
git diff --numstat -M "origin/$parent...HEAD" | rg -q '=>' || fail "no rename detected"
export STUB_LABELS=type:feat
run "$parent" --title t --body-file "$body"
assert_log 'pr create'

case_ "Nested lockfile not counted" "feat: a"
lines 1000 sub/pkg/yarn.lock
export STUB_LABELS=type:feat
run main --title t --body-file "$body"
assert_log 'pr create'

case_ "Lockfile look-alikes counted" "feat: a"
lines 401 my-yarn.lock
lines 400 docs/yarn.lock.md
export STUB_LABELS=type:feat
fails 1 main --title t --body-file "$body"
rg -q '801' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"

case_ "Untracked attributes do not exempt" "feat: a"
lines 801 src/a.txt
export STUB_LABELS=type:feat
for a in linguist-generated binary; do
  echo "* $a" >.gitattributes
  fails 1 main --title t --body-file "$body"
  rg -q '801' "$tmp/err" || fail "$a: stderr: $(cat "$tmp/err")"
  refute_log 'pr '; ! on_remote || fail "pushed"
done
rm .gitattributes

case_ "Untracked attributes do not hide a marker" "feat: a"
mkdir -p src && echo "x = 1  # $marker one pass" >src/a.py
git add src && git commit -q -m "feat: a.py"
echo '* binary' >.gitattributes
fails 1 main --title t --body-file "$body"
rg -qF 'src/a.py' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
rm .gitattributes

# Another process moves the branch or the fetched base right after open-pr.sh compared the IDs: this git
# runs $SWAP first at the next read of the history. The orphan shares no history and exempts every file.
mkdir "$tmp/swap"
printf '#!/usr/bin/env bash\n[ "$1" != rev-list ] || %q $SWAP\nexec %q "$@"\n' "$(command -v git)" "$(command -v git)" >"$tmp/swap/git"
chmod +x "$tmp/swap/git"
attrs="$(echo '* linguist-generated' | git hash-object -w --stdin)"
orphan="$(git commit-tree -m "feat: orphan" "$(printf '100644 blob %s\t.gitattributes\n' "$attrs" | git mktree)")"
for kind in fixup marker size closes; do
  for swap in "reset -q --hard orphan" "update-ref refs/remotes/origin/main orphan" "update-ref refs/remotes/origin/main tip"; do
    case_ "Checks read the approved commits ($kind; $swap)" "feat: a"
    case "$kind" in
      fixup) want="fixup! feat: a"; git commit -q --allow-empty -m "$want" ;;
      marker) want=src/a.py; mkdir -p src; echo "x = 1  # $marker one pass" >src/a.py; git add src; git commit -q -m "feat: a.py" ;;
      size) want="801 changed lines"; lines 801 src/a.txt ;;
      closes) want="Closes o/r#12"; archived "Issue: o/r#12" ;;
    esac
    swap="${swap/%orphan/$orphan}"
    SWAP="${swap/%tip/$(git rev-parse HEAD)}" PATH="$tmp/swap:$PATH" fails 1 main --title t --body-file "$body"
    rg -qF "$want" "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
    [ ! -s "$GH_LOG" ] || fail "gh called: $(cat "$GH_LOG")"; ! on_remote || fail "pushed"
  done
done

case_ "Label read from the approved commits" "fix: a"
export STUB_LABELS=type:bug
SWAP="reset -q --hard $orphan" PATH="$tmp/swap:$PATH" run main --title t --body-file "$body"
assert_log 'pr create .*--label type:bug'

case_ "Stacked PR counted against its parent" "feat: a"
lines 500 src/a.txt
git push -q -u origin HEAD
parent="$branch" branch="$branch-child"
git checkout -q -b "$branch"
lines 500 src/b.txt
export STUB_LABELS=type:feat
run "$parent" --title t --body-file "$body"
assert_log "pr create --base $parent "

case_ "Rewritten parent refused" "feat: a"
lines 500 src/a.txt
git push -q -u origin HEAD
parent="$branch" branch="$branch-child"
git checkout -q -b "$branch"
lines 500 src/b.txt
git checkout -q "$parent"
seq 2 501 >src/a.txt && git commit -q -a --amend --no-edit && git push -q -f origin HEAD
git checkout -q "$branch"
export STUB_LABELS=type:feat
fails 1 "$parent" --title t --body-file "$body"
rg -qF "not based on origin/$parent" "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
refute_log 'pr '; ! on_remote || fail "pushed"

case_ "Branch behind its base opens" "feat: a"
lines 10 src/a.txt
git push -q -u origin HEAD
parent="$branch" branch="$branch-child"
git checkout -q -b "$branch"
lines 10 src/b.txt
git checkout -q "$parent" && lines 10 src/c.txt && git push -q origin HEAD
git checkout -q "$branch"
export STUB_LABELS=type:feat
run "$parent" --title t --body-file "$body"
assert_log "pr create --base $parent "

# merge-pr.sh
merge="$(dirname "$script")/merge-pr.sh"
line() { rg -n -m1 -- "$1" "$GH_LOG" | cut -d: -f1; }
bid="$(printf 'b%.0s' {1..40})" hid="$(printf 'a%.0s' {1..40})" # the approved base and head
view() { # view <state> <isDraft> <mergeable> <mergeStateStatus>: canned pr view for PR 5 from feat/x into main; gh adds the live head
  printf '%s\n' "$1" "$2" "$3" "$4" main feat/x
}
mcase() { # mcase <name>: on main, an open mergeable PR 5; repo o/r allows rebase, not squash
  name="$1"; git checkout -q main; : >"$GH_LOG"; echo "$hid" >"$STUB_LIVE_HEAD"
  STUB_PR_VIEW="$(view OPEN false MERGEABLE CLEAN)"
  export STUB_PR_VIEW STUB_REPO=$'o/r\nfalse\ntrue' STUB_CHILDREN="" STUB_HEAD=feat/x STUB_MERGE_SHA="" STUB_MERGE_FAIL="" STUB_DELETE_FAIL="" STUB_BASE_ID="$bid" STUB_SWAP_HEAD=""
}
mraw() { set +e; out="$("$merge" "$@" 2>"$tmp/err")"; rc=$?; set -e; }
mrun() { mraw "$@" --base-id "$bid" --head-id "$hid"; }
nowrite() { refute_log 'repo edit'; refute_log 'pr edit'; refute_log 'pr merge'; refute_log 'api -X'; }

mcase "Rebase merge deletes the branch"
mrun 5
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
[ "$(rg -c '^pr merge' "$GH_LOG")" -eq 1 ] || fail "merge calls: $(cat "$GH_LOG")"
assert_log "^pr merge 5 --repo o/r --rebase --match-head-commit $hid\$"
assert_log '^api -X DELETE repos/o/r/git/refs/heads/feat/x$'
[ "$(line 'pr merge')" -lt "$(line 'api -X DELETE')" ] || fail "branch deleted before the merge: $(cat "$GH_LOG")"
refute_log 'repo edit'

mcase "Branch delete failure warns"
export STUB_DELETE_FAIL=1
mrun 5
[ "$rc" -eq 0 ] || fail "exit $rc after a remote merge: $(cat "$tmp/err")"
rg -q 'warning.*feat/x' "$tmp/err" || fail "no warning: $(cat "$tmp/err")"
[ "$(rg -c '^pr merge' "$GH_LOG")" -eq 1 ] || fail "merge calls: $(cat "$GH_LOG")"

mcase "Squash merging switched off first"
export STUB_REPO=$'o/r\ntrue\ntrue'
mrun 5
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
assert_log '^repo edit --enable-squash-merge=false$'
[ "$(line 'repo edit')" -lt "$(line 'pr merge')" ] || fail "squash not switched off first: $(cat "$GH_LOG")"

mcase "Child PR retargeted"
export STUB_CHILDREN="6 feat/y"
mrun 5
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
assert_log '^pr edit 6 --repo o/r --base main$'
[ "$(line 'pr merge')" -lt "$(line 'pr edit 6')" ] || fail "child retargeted before the merge: $(cat "$GH_LOG")"
[ "$(line 'pr edit 6')" -lt "$(line 'api -X DELETE')" ] || fail "branch deleted before the retarget: $(cat "$GH_LOG")"
child_steps() { # the rebase, then a push of the ID that exists only after it: never the branch name or an ID known now
  [[ "$out" == *"PR #6 next: git rebase --onto refs/remotes/origin/main $hid feat/y"$'\n'*"git push --force-with-lease origin <child-head-id>:refs/heads/feat/y"* ]] \
    && ! rg -q 'push .* feat/y|[0-9a-f]{40}:refs/heads/feat/y' <<<"$out" || fail "stdout: $out"
}
child_steps

mcase "Failed merge leaves children untouched"
export STUB_CHILDREN="6 feat/y" STUB_MERGE_FAIL=1
mrun 5
[ "$rc" -ne 0 ] || fail "exit 0"
refute_log 'pr edit'; refute_log 'api -X'
[[ "$out" != *"PR #6"* ]] || fail "child steps printed: $out"

mcase "Head swapped after the checks refused by the merge"
other="$(printf 'c%.0s' {1..40})"
# The orphan is on origin, so a merge that does not require the approved head goes through and moves main.
git push -q origin main:refs/heads/feat/x "$orphan:refs/heads/orphan-tmp"
before="$(git rev-parse main)"
export STUB_CHILDREN="6 feat/y" STUB_SWAP_HEAD="$other" STUB_MERGE_SHA="$orphan"
mrun 5
[ "$(cat "$STUB_LIVE_HEAD")" = "$other" ] || fail "head not swapped"
[ "$rc" -ne 0 ] && rg -qx 'head changed' "$tmp/err" || fail "not refused for its head: exit $rc: $(cat "$tmp/err")"
assert_log '^pr merge 5 '
refute_log 'pr edit'; refute_log 'api -X'
[[ "$out" != *"PR #6"* ]] || fail "child steps printed: $out"
git ls-remote --exit-code origin refs/heads/feat/x >/dev/null || fail "head branch deleted"
[ "$(git ls-remote origin refs/heads/main | cut -f1)" = "$before" ] && [ "$(git rev-parse main)" = "$before" ] || fail "main moved"
git push -q origin :refs/heads/feat/x :refs/heads/orphan-tmp

mcase "Bad PR number refused"
for bad in '5; touch INJECTED' 0 007; do
  mrun "$bad"
  [ "$rc" -eq 2 ] || fail "$bad: exit $rc"
  [ ! -s "$GH_LOG" ] || fail "$bad: gh called: $(cat "$GH_LOG")"
done
[ -z "$(find "$tmp" -name INJECTED)" ] || fail "INJECTED was created"

mcase "Merge without approved IDs refused"
for miss in "" "--base-id $bid" "--head-id $hid" "--base-id main --head-id $hid" "--base-id $bid --head-id ${hid:0:12}"; do
  # shellcheck disable=SC2086
  mraw 5 $miss
  [ "$rc" -eq 2 ] || fail "'$miss': exit $rc"
  [ ! -s "$GH_LOG" ] || fail "'$miss': gh called: $(cat "$GH_LOG")"
done

mcase "Changed PR refused"
export STUB_REPO=$'o/r\ntrue\ntrue' STUB_CHILDREN="6 feat/y"
for d in --dry-run ""; do
  for v in head base unreadable; do
    STUB_BASE_ID="$bid" want="$other"; : >"$GH_LOG"; echo "$hid" >"$STUB_LIVE_HEAD"
    case "$v" in
      head) echo "$other" >"$STUB_LIVE_HEAD" ;;
      base) STUB_BASE_ID="$other" ;;
      unreadable) STUB_BASE_ID="" want="cannot read main" ;;
    esac
    mrun 5 $d
    [ "$rc" -eq 1 ] || fail "$v $d: exit $rc"
    rg -qF "$want" "$tmp/err" || fail "$v $d: stderr: $(cat "$tmp/err")"
    nowrite
  done
done

mcase "Cross-repository PR refused" # its head branch name, here feat/x, belongs to another repository
export STUB_REPO=$'o/r\ntrue\ntrue' STUB_CHILDREN="6 feat/y"
for STUB_CROSS in true null ""; do
  export STUB_CROSS
  for d in --dry-run ""; do
    : >"$GH_LOG"; mrun 5 $d
    [ "$rc" -eq 1 ] && [ -z "$out" ] && rg -q 'another repository' "$tmp/err" || fail "'$STUB_CROSS' $d: exit $rc: $out: $(cat "$tmp/err")"
    nowrite
  done
done
unset STUB_CROSS

mcase "GH_REPO picks the repository for every call"
export STUB_REPO=$'x/r\ntrue\ntrue' STUB_CHILDREN="6 feat/y" GH_REPO=x/r
mrun 5; unset GH_REPO
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
for w in 'repo view x/r --json' 'repo edit x/r --enable-squash-merge=false' 'pr merge 5 --repo x/r' 'pr edit 6 --repo x/r' 'api -X DELETE repos/x/r/'; do assert_log "^$w"; done

mcase "PR not open refused"
STUB_PR_VIEW="$(view CLOSED false MERGEABLE CLEAN)"
mrun 5
[ "$rc" -ne 0 ] || fail "exit 0"
rg -q CLOSED "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
nowrite

mcase "Unmergeable PR refused"
export STUB_REPO=$'o/r\ntrue\ntrue' STUB_CHILDREN="6 feat/y"
for v in "true MERGEABLE CLEAN:draft" "false CONFLICTING DIRTY:CONFLICTING" "false MERGEABLE BLOCKED:BLOCKED" "false MERGEABLE DIRTY:DIRTY" "false MERGEABLE BEHIND:BEHIND" "false UNKNOWN UNKNOWN:UNKNOWN"; do
  read -r d m st <<<"${v%%:*}"
  STUB_PR_VIEW="$(view OPEN "$d" "$m" "$st")"; : >"$GH_LOG"
  mrun 5
  [ "$rc" -ne 0 ] || fail "$v: exit 0"
  rg -q "${v##*:}" "$tmp/err" || fail "$v: stderr: $(cat "$tmp/err")"
  nowrite
done

mcase "Rebase merging disabled refused"
export STUB_REPO=$'o/r\nfalse\nfalse'
mrun 5
[ "$rc" -ne 0 ] || fail "exit 0"
rg -q 'rebase merging' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"
nowrite

mcase "Merge dry run"
export STUB_REPO=$'o/r\ntrue\ntrue' STUB_CHILDREN="6 feat/y"
before="$(git rev-parse main)"
mrun 5 --dry-run
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
with_ids="$out"
mraw 5 --dry-run
[ "$rc" -eq 0 ] && [ "$out" = "$with_ids" ] || fail "preview without IDs: exit $rc: $out"
for w in 'gh repo edit --enable-squash-merge=false' 'gh pr edit 6 --repo o/r --base main' "gh pr merge 5 --repo o/r --rebase --match-head-commit $hid" 'gh api -X DELETE repos/o/r/git/refs/heads/feat/x'; do
  [[ "$out" == *"$w"* ]] || fail "stdout lacks $w: $out"
done
[[ "$out" == *"gh pr merge 5"*"gh pr edit 6"*"PR #6 next"*"gh api -X DELETE"* ]] || fail "dry run out of order: $out"
child_steps
[[ "$out" != *--delete-branch* ]] || fail "merge still deletes the branch: $out"
nowrite
[ "$(git rev-parse main)" = "$before" ] || fail "local main moved"

mcase "Local base fast-forwarded"
git checkout -q -b merged && git commit -q --allow-empty -m "feat: merged" && sha="$(git rev-parse HEAD)"
git push -q origin "$sha:refs/heads/merged-tmp" && git checkout -q main && git branch -q -D merged
# No fetch refspec configured: only an explicit refspec updates origin/main.
fetchcfg="$(git config --get-all remote.origin.fetch)"; git config --unset-all remote.origin.fetch
export STUB_MERGE_SHA="$sha"
mrun 5
git config remote.origin.fetch "$fetchcfg"
[ "$rc" -eq 0 ] || fail "exit $rc: $(cat "$tmp/err")"
[ "$(git rev-parse main)" = "$sha" ] || fail "local main not fast-forwarded"

for tag in main origin/main; do # a tag at the old base, named like either ref the fast-forward reads
  mcase "Local base fast-forwarded past a tag named $tag"
  sha="$(git commit-tree -p main -m "feat: merged" 'main^{tree}')"
  git push -q origin "$sha:refs/heads/tagged-tmp"
  export STUB_MERGE_SHA="$sha"
  git tag "$tag" main
  mrun 5
  git tag -d "$tag" >/dev/null
  [ "$rc" -eq 0 ] && [ ! -s "$tmp/err" ] || fail "exit $rc: $(cat "$tmp/err")"
  [ "$(git rev-parse main)" = "$sha" ] || fail "local main not fast-forwarded"
done

mcase "Failed fetch after the merge shows no password"
git remote set-url origin ssh://user:s3cret@github.test/o/r.git
export STUB_SSH_FAIL=git-upload-pack; mrun 5; unset STUB_SSH_FAIL
git remote set-url origin git@github.test:o/r.git
[ "$rc" -eq 0 ] && rg -q 'warning.*fetching main' "$tmp/err" && ! rg -q 's3cret' "$tmp/err" || fail "exit $rc: $(cat "$tmp/err")"

mcase "Local update failure after merge warns"
git checkout -q -b remote-side && git commit -q --allow-empty -m "feat: remote side" && rsha="$(git rev-parse HEAD)"
git push -q origin "$rsha:refs/heads/remote-tmp" && git checkout -q main && git branch -q -D remote-side
export STUB_MERGE_SHA="$rsha" # the merge moves origin/main to a commit local main lacks
git commit -q --allow-empty -m "chore: local only"
local_sha="$(git rev-parse HEAD)"
mrun 5
[ "$rc" -eq 0 ] || fail "exit $rc after a remote merge: $(cat "$tmp/err")"
rg -q 'warning.*main' "$tmp/err" || fail "no warning: $(cat "$tmp/err")"
[ "$(rg -c '^pr merge' "$GH_LOG")" -eq 1 ] || fail "merge calls: $(cat "$GH_LOG")"
[ "$(git rev-parse main)" = "$local_sha" ] || fail "local main changed"
git reset -q --hard "origin/main"

echo "open-pr.test.sh: ok"
