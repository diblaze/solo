#!/usr/bin/env bash
# Print a pushed branch and commit, or check a return against the sent commit.
set -euo pipefail
usage() { echo "usage: handoff-state.sh [<returned-commit> <sent-commit>]" >&2; exit 2; }
die() { echo "handoff-state.sh: $*" >&2; exit 1; }
[ "$#" -eq 0 ] || [ "$#" -eq 2 ] || usage
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

head="$(git rev-parse --verify HEAD)" || die "cannot read checkout"
for id in "$@"; do
  [[ ${#id} == "${#head}" && "$id" =~ ^[0-9a-f]+$ ]] || usage
done
ref="$(git symbolic-ref -q HEAD)" || die "feature branch needed"
case "$ref" in
  refs/heads/main|refs/heads/master) die "feature branch needed" ;;
  refs/heads/*) ;;
  *) die "feature branch needed" ;;
esac
dirty="$(GIT_OPTIONAL_LOCKS=0 git status --porcelain --untracked-files=all --ignore-submodules=none)" || die "git status failed"
[ -z "$dirty" ] || die "dirty tree: $dirty"
if [ "$#" -eq 2 ]; then
  [ "$1" = "$head" ] || die "returned commit differs from checkout"
  [ "$(git cat-file -t "$2" 2>/dev/null)" = commit ] || die "sent commit not found"
  git merge-base --is-ancestor "$2" "$head" || die "return is not a descendant of the sent commit"
fi

unchecked="remote could not be checked"
url="$(git remote get-url --all origin 2>/dev/null)" || die "$unchecked"
push="$(git remote get-url --push --all origin 2>/dev/null)" || die "$unchecked"
[[ -n "$url" && "$url" != *$'\n'* && -n "$push" && "$push" != *$'\n'* ]] || die "$unchecked: ambiguous origin"
remote="$(git ls-remote --symref origin HEAD "$ref" 2>/dev/null)" || die "$unchecked"
# ls-remote patterns also match ref suffixes. Use only exact names.
default="" tip=""
while IFS=$'\t' read -r value name; do
  if [[ "$name" == HEAD && "$value" == "ref: refs/heads/"* ]]; then default="${value#ref: }"; fi
  if [ "$name" = "$ref" ]; then tip="$value"; fi
done <<<"$remote"
[ -n "$default" ] || die "$unchecked: unknown default branch"
[ "$ref" != "$default" ] || die "feature branch needed"
[ "$tip" = "$head" ] || die "remote does not hold this commit at the branch tip"

if [ "$#" -eq 0 ]; then
  printf '%s %s\n' "${ref#refs/heads/}" "$head"
elif [ "$1" = "$2" ]; then
  echo "no commits added"
else
  git log --oneline "$2..$head" || die "cannot list added commits"
fi
