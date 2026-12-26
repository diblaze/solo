#!/usr/bin/env bash
# Usage: merge-pr.sh <n> --base-id <id> --head-id <id> [--dry-run]
# Rebase-merges PR n and deletes its remote branch. Refuses a draft, unmergeable or fork PR before any
# write, and a PR whose head or live base is not the verified and approved full commit ID given
# (--dry-run may leave the IDs out); the merge request itself requires that head. Switches squash
# merging off first when the repo allows it, merges, then retargets open PRs stacked on the branch
# onto its base and prints the rebase and lease push each still needs, then deletes the branch and
# fast-forwards the local base when it is checked out.
# --dry-run runs every check and read-only gh call, and prints the writes instead.
set -euo pipefail
usage() { echo "usage: merge-pr.sh <n> --base-id <id> --head-id <id> [--dry-run]" >&2; exit 2; }
die() { echo "merge-pr.sh: $*" >&2; exit 1; }
n="${1:-}" base_id="" head_id="" dry=""
[[ "$n" =~ ^[1-9][0-9]*$ ]] || usage
shift
while [ $# -gt 0 ]; do
  case "$1" in
    --base-id) [ $# -ge 2 ] || usage; base_id="$2"; shift 2 ;;
    --head-id) [ $# -ge 2 ] || usage; head_id="$2"; shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) usage ;;
  esac
done
for id in "$base_id" "$head_id"; do
  [[ "$id" =~ ^([0-9a-f]{40}|[0-9a-f]{64})$ ]] || { [ -z "$id" ] && [ -n "$dry" ]; } || usage
done
. "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../plan/scripts" && pwd)/common.sh"

pr="$(gh pr view "$n" --json state,isDraft,mergeable,mergeStateStatus,baseRefName,headRefName,isCrossRepository,headRefOid \
  --jq '.state, .isDraft, .mergeable, .mergeStateStatus, .baseRefName, .headRefName, .isCrossRepository, .headRefOid')"
{ read -r state; read -r draft; read -r mergeable; read -r mstate; read -r base; read -r head; read -r cross; read -r oid; } <<<"$pr"
[ "$state" = OPEN ] || die "PR #$n is $state, not OPEN"
# Everything below finds the head branch by name in this repository; a fork's could be an unrelated one here.
[ "$cross" = false ] || die "PR #$n comes from another repository, or gh does not say; merge it on GitHub"
[ "$draft" != true ] || die "PR #$n is a draft; mark it ready first"
[ "${head_id:-$oid}" = "$oid" ] || die "PR #$n head is now $oid, not the approved $head_id; verify and ask again"
[ "$mergeable" != CONFLICTING ] || die "PR #$n is CONFLICTING with $base; rebase it first"
case "$mstate" in
  BLOCKED|DIRTY) die "PR #$n merge state is $mstate: required checks or reviews missing, or conflicts" ;;
  BEHIND) die "PR #$n merge state is BEHIND: update the branch with $base first" ;;
  UNKNOWN) die "PR #$n merge state is UNKNOWN: GitHub is still computing it; rerun in a moment" ;;
esac
# gh pr follows GH_REPO; gh repo needs it named.
settings="$(gh repo view ${GH_REPO:+"$GH_REPO"} --json nameWithOwner,squashMergeAllowed,rebaseMergeAllowed --jq '.nameWithOwner, .squashMergeAllowed, .rebaseMergeAllowed')"
{ read -r repo; read -r squash; read -r rebase; } <<<"$settings"
[ "$rebase" = true ] || die "rebase merging is disabled in this repository; enable it first"
children="$(gh pr list --base "$head" --state open --json number,headRefName --jq '.[] | "\(.number) \(.headRefName)"')"
# Read last, from the branch itself: gh can make the merge require a head, not a base.
base_now="$(gh api "repos/$repo/git/ref/heads/$base" --jq .object.sha)" || die "cannot read $base from $repo"
[ "${base_id:-$base_now}" = "$base_now" ] || die "$base is now $base_now, not the approved $base_id; verify and ask again"

[ "$squash" != true ] || write gh repo edit ${GH_REPO:+"$GH_REPO"} --enable-squash-merge=false
# --repo keeps gh off local branches (no checkout, no local delete). The branch is deleted below,
# so a failed merge leaves every child PR untouched.
write gh pr merge "$n" --repo "$repo" --rebase --match-head-commit "$oid"
# Retarget before the delete: deleting the head branch could close the PRs stacked on it.
while read -r c _; do [ -z "$c" ] || write gh pr edit "$c" --repo "$repo" --base "$base"; done <<<"$children"
# The rebase can conflict, so it is printed for the caller, not run. It makes new commits, so the ID to
# verify, approve and push exists only after it: the push carries a placeholder, never the branch name.
while read -r c cb; do
  [ -n "$c" ] || continue
  echo "PR #$c next: git rebase --onto refs/remotes/origin/$base $oid $cb"
  echo "PR #$c once <child-head-id>, the rebased tip, is verified and approved: git push --force-with-lease origin <child-head-id>:refs/heads/$cb"
done <<<"$children"
# The PR is merged now: a branch delete or local update that fails is a warning, not a failure.
write gh api -X DELETE "repos/$repo/git/refs/heads/$head" || echo "merge-pr.sh: warning: PR #$n merged, but deleting branch $head failed" >&2
[ -z "$dry" ] || exit 0
# git and ssh can name the user or password in origin's URL when they fail.
if ! git fetch -q origin "+refs/heads/$base:refs/remotes/origin/$base" 2>&1 | sed -E 's/[^[:space:]]*@/***@/g' >&2; then
  echo "merge-pr.sh: warning: PR #$n merged, but fetching $base failed" >&2
elif [ "$(git symbolic-ref -q HEAD)" = "refs/heads/$base" ] && ! git merge -q --ff-only "refs/remotes/origin/$base"; then
  echo "merge-pr.sh: warning: PR #$n merged, but local $base did not fast-forward to origin/$base" >&2
fi
