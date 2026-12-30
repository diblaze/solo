#!/usr/bin/env bash
# Usage: open-pr.sh <base> --title <t> --body-file <f> --base-id <id> --head-id <id> [--draft [--autopilot <run>]] [--dry-run]
# (clean tree, on the PR branch). The IDs are the full commit IDs of the verified and approved base on
# origin and HEAD: a mismatch with the freshly fetched base or HEAD is refused before any write, and only
# <head-id> is pushed. --dry-run may leave them out.
# Pushes the branch and opens its PR labelled type:feat|bug|chore (from the commit
# subjects) and assigned to @me, or updates the branch's open PR. Prints the PR URL.
# Refuses more than 800 changed lines ahead of base (openspec/, lockfiles, linguist-generated
# and binary files not counted) unless the body has an `Oversize: <reason>` line; such a branch not
# based on origin/<base> (a rewritten parent PR) is told to rebase first. Refuses a fixup!, squash! or
# amend! commit, and an added line outside openspec/ that holds a ponytail marker after a comment token
# (outside inline code spans and a Markdown file's heading hashes).
# --dry-run runs every check and read-only gh call, and prints the writes instead.
# --draft refuses a branch with an open PR that is not a draft, or with more than one.
# --autopilot replaces the user's yes with the run's single-use grant: the writes are worked out again and
# autopilot must accept exactly these before the push, and the draft's again after it, else the run pauses.
# The push expects the commit origin held when the writes were worked out and carries no tag or submodule.
# gh reads the body on stdin, from the grant, so a file changed meanwhile never reaches the draft.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage() { echo "usage: open-pr.sh <base> --title <t> --body-file <f> --base-id <id> --head-id <id> [--draft [--autopilot <run>]] [--dry-run]" >&2; exit 2; }
autopilot() { "$here/../../autopilot/scripts/run.sh" "$@"; }
refused() { local code=$?; echo "$text" >&2; exit "$code"; } # stdout is for the PR URL
die() {
  echo "open-pr.sh: $*" >&2
  [ -z "$run" ] || [ -n "$dry" ] || autopilot pause "$run" "open-pr.sh refused: $*" >&2 || true
  exit 1
}
redact() { sed -E 's/[^[:space:]]*@/***@/g' >&2; } # git and ssh can name the user or password in origin's URL when they fail
base="" title="" body="" base_id="" head_id="" draft="" run="" dry=""
while [ $# -gt 0 ]; do
  case "$1" in
    --title) [ $# -ge 2 ] || usage; title="$2"; shift 2 ;;
    --body-file) [ $# -ge 2 ] || usage; body="$2"; shift 2 ;;
    --base-id) [ $# -ge 2 ] || usage; base_id="$2"; shift 2 ;;
    --head-id) [ $# -ge 2 ] || usage; head_id="$2"; shift 2 ;;
    --draft) draft=1; shift ;;
    --autopilot) [ $# -ge 2 ] && [ -n "$2" ] || usage; run="$2"; shift 2 ;;
    --dry-run) dry=1; shift ;;
    -*) usage ;;
    *) [ -z "$base" ] || usage; base="$1"; shift ;;
  esac
done
if [ -z "$base" ] || [ -z "$title" ] || [ -z "$body" ] || { [ -n "$run" ] && [ -z "$draft" ]; }; then usage; fi
for id in "$base_id" "$head_id"; do
  [[ "$id" =~ ^([0-9a-f]{40}|[0-9a-f]{64})$ ]] || { [ -z "$id" ] && [ -n "$dry" ]; } || usage
done
[ -f "$body" ] || die "no body file $body"
body="$(cd "$(dirname "$body")" && pwd)/$(basename "$body")"
. "$here/../../plan/scripts/common.sh"

branch="$(git symbolic-ref -q HEAD)" || die "detached HEAD; switch to the PR branch"
branch="${branch#refs/heads/}" # full ref names here and for the base: a tag wins over a short name
[ "$branch" != "$base" ] || die "on the base branch $base; switch to the PR branch"
git fetch -q origin "+refs/heads/$base:refs/remotes/origin/$base" 2>&1 | redact || die "cannot fetch $base from origin"
ref="origin/$base"
base_now="$(git rev-parse "refs/remotes/$ref")" head_now="$(git rev-parse HEAD)"
[ "${base_id:-$base_now}" = "$base_now" ] || die "$ref is now $base_now, not the approved $base_id; verify and ask again"
[ "${head_id:-$head_now}" = "$head_now" ] || die "HEAD is now $head_now, not the approved $head_id; verify and ask again"
# From here on only these two IDs are read: HEAD and $ref can move while the checks run.
commits="$base_now..$head_now" changes="$base_now...$head_now"
[ "$(git rev-list --count "$commits")" -gt 0 ] || die "no commits ahead of $ref"
tracked_clean || die "working tree not clean"

subjects="$(git log --format=%s "$commits")"
fixup="$(rg -m1 '^(fixup|squash|amend)! ' <<<"$subjects" || true)"
[ -z "$fixup" ] || die "unsquashed commit '$fixup'; autosquash onto $ref first"
# A ceiling marker right after a comment token, also one directly after code. Inline code spans (a run
# of backticks to the next run of the same length) are masked first, and so is a Markdown file's heading
# hashes, so a marker quoted or titled in Markdown passes. Attributes come from the commit, not the work
# tree: an untracked .gitattributes must not hide a file as binary.
marked="$(git --attr-source="$head_now" -c core.quotePath=false diff -U0 --inter-hunk-context=0 --no-prefix --no-color --no-ext-diff --no-textconv "$changes" -- . ':(exclude)openspec' \
  | added_lines | awk '
    function unspan(t,   out, run, k, rest, s, off, p) {
      out = ""
      while (match(t, /`+/)) {
        run = substr(t, RSTART, RLENGTH); k = RLENGTH
        out = out substr(t, 1, RSTART - 1); rest = substr(t, RSTART + k)
        s = rest; off = 0; p = 0
        while (match(s, /`+/)) {
          if (RLENGTH == k) { p = off + RSTART; break }
          off += RSTART + RLENGTH - 1; s = substr(s, RSTART + RLENGTH)
        }
        if (p) t = substr(rest, p + k)
        else { out = out run; t = rest }
      }
      return out t
    }
    match($0, /:[0-9]+: /) {
      path = substr($0, 1, RSTART - 1); head = substr($0, 1, RSTART + RLENGTH - 1); t = substr($0, RSTART + RLENGTH)
      if (path ~ /\.(md|mdx|markdown)$/) sub(/^ ? ? ?#+([ \t]|$)/, "", t)
      print head unspan(t)
    }' \
  | { rg -o -r '$1' '^(.*?):[0-9]+: .*(?:#|//|--|/\*|<!--)\s*ponytai[l]:' || true; })"
[ -z "$marked" ] || die "${marked%%$'\n'*} adds a ceiling marker; implement the upgrade or delete the marker"
if rg -q '^feat(\([^)]*\))?!?:' <<<"$subjects"; then kind=feat
elif rg -q '^fix(\([^)]*\))?!?:' <<<"$subjects"; then kind=bug
else kind=chore; fi
label="type:$kind"

# issue_of reads a file, so the commit's proposals are written out under their own paths.
snap="$(mktemp -d)"
trap 'rm -rf "$snap"' EXIT
source="$body" # what gh reads
if [ -n "$run" ]; then
  cp -- "$body" "$snap/body" || die "cannot read $body"
  body="$snap/body" source=- # checked here and compared with the grant below
fi
while IFS= read -r proposal; do
  [ -n "$proposal" ] || continue
  mkdir -p "$snap/${proposal%/*}"
  git show "$head_now:$proposal" >"$snap/$proposal"
  issue="$(cd "$snap" && issue_of "$proposal")"
  [ -z "$issue" ] || rg -qwF "Closes $issue" "$body" || die "body lacks 'Closes $issue' (from $proposal)"
done < <(git diff --name-only --diff-filter=A "$changes" -- 'openspec/changes/archive/*/proposal.md')

lockfiles='(^|/)(uv\.lock|poetry\.lock|Cargo\.lock|go\.sum|package-lock\.json|npm-shrinkwrap\.json|yarn\.lock|pnpm-lock\.yaml|bun\.lockb?|composer\.lock|Gemfile\.lock|pubspec\.lock)$'
paths=() counts=()
# -z keeps paths unquoted; a rename row has an empty path field, then the old and the new path.
while IFS=$'\t' read -r -d '' add del path; do
  [ -n "$path" ] || { IFS= read -r -d '' path && IFS= read -r -d '' path; }
  [ "$add" != - ] && ! [[ "$path" =~ $lockfiles ]] || continue
  paths+=("$path") counts+=($((add + del)))
done < <(git --attr-source="$head_now" -c core.quotePath=false diff --numstat -z -M "$changes" -- . ':(exclude)openspec')
size=0 i=0
if [ ${#paths[@]} -gt 0 ]; then
  while IFS= read -r -d '' _ && IFS= read -r -d '' _ && IFS= read -r -d '' val; do
    case "$val" in set | true) ;; *) size=$((size + counts[i])) ;; esac
    i=$((i + 1))
  done < <(printf '%s\0' "${paths[@]}" | git check-attr --source "$head_now" --stdin -z linguist-generated)
fi
[ "$i" -eq ${#paths[@]} ] || die "git check-attr failed"
if [ "$size" -gt 800 ] && ! rg -q '^Oversize:\s*\S' "$body"; then
  # Only here: a branch merely behind its base still opens, but a rewritten parent inflates the count.
  git merge-base --is-ancestor "$base_now" "$head_now" || die "branch is not based on $ref; rebase onto it first"
  die "$size changed lines over the 800 limit; split into stacked PRs or add 'Oversize: <reason>' to the body"
fi

# The branch goes to origin, the PR to the repository gh picks: another one when origin is a fork. There a
# bare --head means a branch of that other repository, so the fork's owner goes in front. Origin's URL can
# hold a password: only the host/owner/name cut out here reaches gh or a message.
url="$(git remote get-url --push --all origin)"
[[ "$url" != *$'\n'* ]] || die "origin has more than one push URL, and git pushes to all of them; keep one"
[[ "$url" =~ ^((https?|ssh)://)?([^/]*@)?([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]+)?[:/]/?([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)/*$ ]] \
  || die "origin's push URL names no GitHub repository"
host="${BASH_REMATCH[4]}" repo="${BASH_REMATCH[6]%.git}"
# Like gh: an SSH host can be an alias from the SSH config, or GitHub's SSH-over-443 host.
[[ "${BASH_REMATCH[2]}" == http* ]] || host="$(ssh -G "$host" | rg -o -r '$1' '^hostname (.+)')"
host="${host,,}"; [ "$host" != ssh.github.com ] || host=github.com
repo="$host/$repo" head="$branch"
# gh pr and gh label follow GH_REPO, a bare gh repo view does not.
target="$(gh repo view ${GH_REPO:+"$GH_REPO"} --json url --jq .url)" target="${target#*://}"
if [ "${repo,,}" = "${target,,}" ]; then repo="$target"
else
  [ "$host" = "${target%%/*}" ] || die "origin pushes to $repo, but gh opens the PR in $target"
  info="$(gh repo view "$repo" --json url,isInOrganization,parent --jq '.url, .isInOrganization, "\(.parent.owner.login)/\(.parent.name)"')" || die "cannot read $repo"
  { read -r repo; read -r org; read -r parent; } <<<"$info"
  repo="${repo#*://}" # the current name, so a renamed origin is still the same repository
fi
if [ "$repo" != "$target" ]; then
  [ "$host/$parent" = "$target" ] || die "origin pushes to $repo, which is not $target or a fork of it"
  [ "$org" = false ] || die "origin pushes to $repo, an organization's fork, which gh pr create --head cannot name"
  head="${repo#*/}" head="${head%/*}:$branch"
  [ -z "$run" ] || die "origin pushes to the fork $repo; autopilot publishes only in $target itself"
fi
[ -z "$run" ] || export GH_REPO="$target" # keep all subsequent calls on this repository
# Also when origin pushes to the PR's repository: it can fetch from another one.
live="$(gh api "repos/${target#*/}/git/ref/heads/$base" --hostname "$host" --jq .object.sha)" || die "cannot read $base from $target"
[ "$live" = "$base_now" ] || die "$base is $live in $target, not the approved $base_now fetched from origin; sync origin if it is a fork, verify and ask again"

# --head takes no owner here, so every fork's branch of that name is listed; the filter keeps origin's.
pr="$(gh pr list --head "$branch" --limit 1000 --json number,headRepository,headRepositoryOwner,isDraft \
  --jq ".[] | select(\"\(.headRepositoryOwner.login)/\(.headRepository.name)\" == \"${repo#*/}\") | [.number, (.isDraft == true)] | @tsv")"
read -r n is_draft <<<"$pr"
if [ -n "$draft" ] && [[ "$pr" == *$'\n'* ]]; then
  die "$branch has several open PRs ($(cut -f1 <<<"$pr" | sed 's/^/#/' | paste -sd ' ' -)); refusing to pick one"
fi
if [ -n "$draft" ] && [ -n "$n" ] && [ "$is_draft" != true ]; then
  die "cannot confirm PR #$n is a draft; refusing to update it"
fi

# Every write is worked out before the first one runs.
# History is rewritten before a PR opens (fixup, autosquash), so every push is a lease push.
push=(git push -q --force-with-lease origin "$head_now:refs/heads/$branch")
if [ -n "$run" ]; then
  # A bare lease trusts the tracking ref, which any fetch moves. Autopilot records its own pushes.
  # ls-remote also lists longer refs that end in this one.
  tip="$({ git ls-remote origin "refs/heads/$branch" 2>&1 >&3 | redact; } 3>&1 |
    awk -v ref="refs/heads/$branch" '$2 == ref {print $1}')" || die "cannot read $branch from origin"
  push=(git push -q --no-follow-tags --recurse-submodules=no "--force-with-lease=refs/heads/$branch:$tip" origin "$head_now:refs/heads/$branch")
fi
if [ -n "$n" ]; then
  stale=()
  while IFS= read -r l; do
    [ -z "$l" ] || [ "$l" = "$label" ] || stale+=(--remove-label "$l")
  done < <(gh pr view "$n" --json labels --jq '.labels[].name | select(startswith("type:"))')
  pull=(gh pr edit "$n" --base "$base" --title "$title" --body-file "$source" --add-label "$label" ${stale[@]+"${stale[@]}"} --add-assignee @me)
else
  # --head keeps gh from pushing the current branch itself.
  pull=(gh pr create --base "$base" --head "$head" --title "$title" --body-file "$source" --label "$label" --assignee @me)
  [ -z "$draft" ] || pull+=(--draft)
fi

if [ -n "$run" ] && [ -z "$dry" ]; then
  # A missing label shows up as one more write, which no grant holds, so it is never created here.
  text="$({ dry=1 ensure_label "$kind"; dry=1 write "${push[@]}"; dry=1 write "${pull[@]}"; } | autopilot use "$run" publish)" || refused
  cmp -s -- "$body" - <<<"$text" || die "the body changed after it was granted"
else ensure_label "$kind"; fi
{ write "${push[@]}" 2>&1 >&3 | redact; } 3>&1
# push -u sets no upstream when the source is a commit ID.
if [ -z "$dry" ]; then
  git config "branch.$branch.remote" origin
  git config "branch.$branch.merge" "refs/heads/$branch"
fi
if [ -n "$run" ] && [ -z "$dry" ]; then
  # The push took time: the run, its grant and the draft must still be what they were.
  text="$(dry=1 write "${pull[@]}" | autopilot use "$run" publish)" || refused
  exec <<<"$text"
fi
if [ -n "$n" ] || [ -n "$dry" ]; then
  write "${pull[@]}"
  [ -n "$dry" ] || gh pr view "$n" --json url --jq .url
else
  # The URL is the one create prints: gh pr view would read a numeric branch name as a PR number.
  out="$("${pull[@]}")"
  rg '^https://\S+$' <<<"$out" | tail -n 1 || die "gh pr create succeeded but printed no PR URL"
fi
