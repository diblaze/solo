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

# Resolve nested attributes without git-lfs. Keep the loop in this shell and
# let pipefail catch any stage failing, even after partial output.
shopt -s lastpipe
assets=()
git ls-files -z --stage |
  while IFS= read -r -d '' entry; do
    # With core.symlinks=false the worktree holds the link target as text.
    [[ "$entry" == '120000 '* ]] && continue
    printf '%s\0' "${entry#*$'\t'}" || exit 1
  done |
  git check-attr --cached -z --stdin filter |
  while IFS= read -r -d '' path; do
    IFS= read -r -d '' attr && IFS= read -r -d '' filter && [ "$attr" = filter ] || die "invalid LFS attributes"
    if [[ "$filter" = lfs && ! -L "$path" ]]; then
      [[ -f "$path" && -r "$path" ]] || die "missing LFS content: $path"
      [ -s "$path" ] || continue
      assets+=("$path")
    fi
    # A pointer can outlive its attribute, or look full to ls-files when
    # the pointer has the same byte count as the object.
    if [[ -f "$path" && ! -L "$path" ]] && {
      IFS= read -r -d '' -n 8 prefix && [ "$prefix" = 'version ' ] &&
        ! IFS= read -r -d '' -n 1024 pointer &&
        [[ "$pointer" =~ ^https://(git-lfs|hawser)\.github\.com/spec/v1[[:space:]] &&
           "$pointer" =~ $'\noid sha256:'[0-9a-f]{64}[[:space:]] &&
           "$pointer" =~ $'\nsize '[0-9]+[[:space:]] ]]
    } <"$path"; then
      die "LFS pointer: $path"
    fi
  done || die "cannot check LFS attributes"

lfs=no
if [ "${#assets[@]}" -gt 0 ]; then
  lfs=yes
  listing="$(git lfs ls-files)" || die "git-lfs missing or LFS listing failed"
  declare -A full=()
  while IFS= read -r line; do
    [[ "$line" =~ ^[0-9a-f]+\ ([-*])\ (.+)$ ]] || die "invalid LFS listing for ${assets[0]}"
    [ "${BASH_REMATCH[1]}" = '*' ] || die "LFS pointer: ${BASH_REMATCH[2]}"
    full["${BASH_REMATCH[2]}"]=1
  done <<<"$listing"
  for path in "${assets[@]}"; do
    [ "${full[$path]:-}" = 1 ] || die "missing LFS content: $path"
  done
fi

if [ "$#" -eq 0 ]; then
  printf '%s %s\n' "${ref#refs/heads/}" "$head"
elif [ "$1" = "$2" ]; then
  echo "no commits added"
else
  git log --oneline "$2..$head" || die "cannot list added commits"
fi
printf 'lfs: %s\n' "$lfs"
