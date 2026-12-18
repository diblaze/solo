#!/usr/bin/env bash
# Usage: placeholders.sh <base>
# Scans only the lines added since the merge base with <base>, committed, uncommitted or in an
# untracked file, outside openspec/ and the secret files of SECURITY.md's deny list. Reports to-do and
# not-implemented markers, focused tests and skips that take no condition; a skip with a condition passes.
# A committed or staged rename is scanned for its changes only; a plain `mv` not yet staged is an
# untracked file and is scanned whole. The scan reads one line at a time: a skip whose title sits on
# the next line is neither reported nor passed; check those by eye.
# Output: one `path:line: text` per hit. Exit 1 on any hit, 2 on bad usage, an unknown base or a failed
# git call (nothing was scanned).
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: placeholders.sh <base>" >&2; exit 2; }
base="$1"
. "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../plan/scripts" && pwd)/common.sh"
git rev-parse --verify --quiet "$base^{commit}" >/dev/null || { echo "placeholders.sh: unknown ref $base" >&2; exit 2; }
mb="$(git merge-base "$base" HEAD)" || { echo "placeholders.sh: $base and HEAD share no history" >&2; exit 2; }

# Each pattern is written so this file's own lines do not match it.
pats=(
  'TOD[O]|FIXM[E]|NotImplemente[d]'
  '\b(it|test|describe)\.only\('
  '\bx(it|describe)\('
  '\b(it|test|describe)\.skip\(\s*([\x27"`]|\))'
  '\bpytest\.skip\('
  '@([\w.]+\.)?skip\b'
)
re="^.*?:[0-9]+: .*(?:$(IFS='|'; echo "${pats[*]}"))"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
gitfail() { echo "placeholders.sh: git $1 failed; nothing was scanned" >&2; exit 2; }
# Not scanned: the planning folder and the secret files SECURITY.md's deny list keeps Claude Code from reading.
scope=(. ':(exclude)openspec')
for p in .env '.env.*' 'secrets/**' '*.sops*' keys.txt auth.json; do scope+=(":(exclude,glob)**/$p"); done
diff=(git -c core.quotePath=false diff -U0 --inter-hunk-context=0 --no-prefix --no-color --no-ext-diff --no-textconv)
"${diff[@]}" --find-renames "$mb" -- "${scope[@]}" >"$tmp/diff" || gitfail diff
git ls-files -z --others --exclude-standard -- "${scope[@]}" >"$tmp/new" || gitfail ls-files
while IFS= read -r -d '' f; do
  rc=0
  "${diff[@]}" --no-index -- /dev/null "$f" >>"$tmp/diff" || rc=$?
  [ "$rc" -le 1 ] || gitfail "diff --no-index $f"
done <"$tmp/new"
added_lines <"$tmp/diff" >"$tmp/lines"
rc=0
rg -N -- "$re" "$tmp/lines" || rc=$?
case "$rc" in 0) exit 1 ;; 1) exit 0 ;; *) exit "$rc" ;; esac
