#!/usr/bin/env bash
# Usage: open-pr.sh <base> --title <t> --body-file <f> [--dry-run]   (clean tree, on the PR branch)
# Pushes the branch and opens its PR labelled type:feat|bug|chore (from the commit
# subjects) and assigned to @me, or updates the branch's open PR. Prints the PR URL.
# Refuses more than 800 changed lines ahead of base (openspec/, lockfiles, linguist-generated
# and binary files not counted) unless the body has an `Oversize: <reason>` line; such a branch not
# based on origin/<base> (a rewritten parent PR) is told to rebase first. Refuses a fixup!, squash! or
# amend! commit, and an added line outside openspec/ that holds a ponytail marker after a comment token
# (outside inline code spans and a Markdown file's heading hashes).
# --dry-run runs every check and read-only gh call, and prints the writes instead.
set -euo pipefail
usage() { echo "usage: open-pr.sh <base> --title <t> --body-file <f> [--dry-run]" >&2; exit 2; }
die() { echo "open-pr.sh: $*" >&2; exit 1; }

base="" title="" body="" dry=""
while [ $# -gt 0 ]; do
  case "$1" in
    --title) [ $# -ge 2 ] || usage; title="$2"; shift 2 ;;
    --body-file) [ $# -ge 2 ] || usage; body="$2"; shift 2 ;;
    --dry-run) dry=1; shift ;;
    -*) usage ;;
    *) [ -z "$base" ] || usage; base="$1"; shift ;;
  esac
done
if [ -z "$base" ] || [ -z "$title" ] || [ -z "$body" ]; then usage; fi
[ -f "$body" ] || die "no body file $body"
body="$(cd "$(dirname "$body")" && pwd)/$(basename "$body")"
. "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../plan/scripts" && pwd)/common.sh"

branch="$(git rev-parse --abbrev-ref HEAD)"
[ "$branch" != "$base" ] || die "on the base branch $base; switch to the PR branch"
git fetch -q origin "+refs/heads/$base:refs/remotes/origin/$base" || die "cannot fetch $base from origin"
ref="origin/$base"
[ "$(git rev-list --count "$ref..HEAD")" -gt 0 ] || die "no commits ahead of $ref"
tracked_clean || die "working tree not clean"

subjects="$(git log --format=%s "$ref..HEAD")"
fixup="$(rg -m1 '^(fixup|squash|amend)! ' <<<"$subjects" || true)"
[ -z "$fixup" ] || die "unsquashed commit '$fixup'; autosquash onto $ref first"
# A ceiling marker right after a comment token, also one directly after code. Inline code spans (a run
# of backticks to the next run of the same length) are masked first, and so is a Markdown file's heading
# hashes, so a marker quoted or titled in Markdown passes.
marked="$(git -c core.quotePath=false diff -U0 --inter-hunk-context=0 --no-prefix --no-color --no-ext-diff --no-textconv "$ref...HEAD" -- . ':(exclude)openspec' \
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

while IFS= read -r proposal; do
  [ -n "$proposal" ] || continue
  issue="$(issue_of "$proposal")"
  [ -z "$issue" ] || rg -qwF "Closes $issue" "$body" || die "body lacks 'Closes $issue' (from $proposal)"
done < <(git diff --name-only --diff-filter=A "$ref...HEAD" -- 'openspec/changes/archive/*/proposal.md')

lockfiles='(^|/)(uv\.lock|poetry\.lock|Cargo\.lock|go\.sum|package-lock\.json|npm-shrinkwrap\.json|yarn\.lock|pnpm-lock\.yaml|bun\.lockb?|composer\.lock|Gemfile\.lock|pubspec\.lock)$'
paths=() counts=()
# -z keeps paths unquoted; a rename row has an empty path field, then the old and the new path.
while IFS=$'\t' read -r -d '' add del path; do
  [ -n "$path" ] || { IFS= read -r -d '' path && IFS= read -r -d '' path; }
  [ "$add" != - ] && ! [[ "$path" =~ $lockfiles ]] || continue
  paths+=("$path") counts+=($((add + del)))
done < <(git -c core.quotePath=false diff --numstat -z -M "$ref...HEAD" -- . ':(exclude)openspec')
size=0 i=0
if [ ${#paths[@]} -gt 0 ]; then
  # Attributes from the commit, not the work tree: an untracked .gitattributes must not exempt anything.
  while IFS= read -r -d '' _ && IFS= read -r -d '' _ && IFS= read -r -d '' val; do
    case "$val" in set | true) ;; *) size=$((size + counts[i])) ;; esac
    i=$((i + 1))
  done < <(printf '%s\0' "${paths[@]}" | git check-attr --source HEAD --stdin -z linguist-generated)
fi
[ "$i" -eq ${#paths[@]} ] || die "git check-attr failed"
if [ "$size" -gt 800 ] && ! rg -q '^Oversize:\s*\S' "$body"; then
  # Only here: a branch merely behind its base still opens, but a rewritten parent inflates the count.
  git merge-base --is-ancestor "$ref" HEAD || die "branch is not based on $ref; rebase onto it first"
  die "$size changed lines over the 800 limit; split into stacked PRs or add 'Oversize: <reason>' to the body"
fi

ensure_label "$kind"

n="$(gh pr list --head "$branch" --json number --jq '.[0].number // empty')"
# History is rewritten before a PR opens (fixup, autosquash), so every push is a lease push.
write git push -q --force-with-lease -u origin HEAD
if [ -n "$n" ]; then
  stale=()
  while IFS= read -r l; do
    [ -z "$l" ] || [ "$l" = "$label" ] || stale+=(--remove-label "$l")
  done < <(gh pr view "$n" --json labels --jq '.labels[].name | select(startswith("type:"))')
  write gh pr edit "$n" --base "$base" --title "$title" --body-file "$body" --add-label "$label" ${stale[@]+"${stale[@]}"} --add-assignee @me
else
  write gh pr create --base "$base" --title "$title" --body-file "$body" --label "$label" --assignee @me
fi
# The URL comes from pr view, not create/edit stdout, so it is exactly one line.
[ -n "$dry" ] || gh pr view ${n:+"$n"} --json url --jq .url
