#!/usr/bin/env bash
# Offline tests for placeholders.sh: throwaway repos whose base is refs/remotes/origin/main.
# Usage: bash skills/execute/scripts/placeholders.test.sh
set -euo pipefail
# Throwaway repos below must not inherit a caller's repo (git rebase --exec exports GIT_DIR).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
SCAN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/placeholders.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_CEILING_DIRECTORIES="$tmp"

# Fixtures are split so this file passes the scan it tests.
todo="// TO""DO: later" only="it.on""ly('x', fn)"

fail() { echo "FAIL: $case: $*" >&2; exit 1; }
# scan <rc> [base]: run placeholders.sh, keep stdout/stderr in $tmp/out, $tmp/err, assert its exit code.
scan() {
  local want="$1" rc=0
  "$SCAN" "${2:-origin/main}" >"$tmp/out" 2>"$tmp/err" || rc=$?
  [ "$rc" -eq "$want" ] || fail "exit $rc, want $want (stdout: $(cat "$tmp/out"); stderr: $(cat "$tmp/err"))"
}
# newrepo <case> <path=text…>: a repo whose first commit, also origin/main, holds the given files.
newrepo() {
  case="$1"; shift
  cd "$(mktemp -d "$tmp/r.XXXX")"
  git init -q -b main && git config user.email t@example.com && git config user.name t
  local f
  for f in "$@"; do mkdir -p "$(dirname "${f%%=*}")" && printf '%s\n' "${f#*=}" >"${f%%=*}"; done
  touch keep && git add -A && git commit -q -m base && git update-ref refs/remotes/origin/main HEAD
}
# add <path> <line…>: append lines to a file and commit it.
add() {
  local f="$1"; shift
  mkdir -p "$(dirname "$f")" && printf '%s\n' "$@" >>"$f" && git add -A && git commit -q -m "add $f"
}

newrepo "Old placeholder in a touched file ignored" "src/a.js=$todo"
add src/a.js 'const x = 1;'
scan 0
[ ! -s "$tmp/out" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Added placeholder reported" "src/a.js=a"
add src/a.js 'b' "$todo"
scan 1
[ "$(cat "$tmp/out")" = "src/a.js:3: $todo" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Uncommitted and untracked work scanned" "src/a.test.js=a"
printf '%s\n' "$only" >>src/a.test.js
printf '%s\n' "$todo" >new.js
scan 1
rg -qxF "src/a.test.js:2: $only" "$tmp/out" && rg -qxF "new.js:1: $todo" "$tmp/out" || fail "stdout: $(cat "$tmp/out")"

newrepo "Planning folder not scanned"
add openspec/changes/x/tasks.md "$todo"
scan 0
[ ! -s "$tmp/out" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Unknown base refused"
scan 2 origin/nope
rg -qF 'origin/nope' "$tmp/err" || fail "stderr: $(cat "$tmp/err")"

newrepo "Bare skip reported"
add t.js "test.sk""ip('slow', fn)"
add t.py "pytest.sk""ip(\"later\")" "@pytest.mark.sk""ip(reason=\"x\")"
scan 1
[ "$(wc -l <"$tmp/out")" -eq 3 ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Conditional skip passes"
add t.js "test.sk""ip(isWindows, 'no symlinks')" 'React.Children.only(c)'
add t.py "@pytest.mark.sk""ipif(sys.platform == \"win32\", reason=\"x\")"
scan 0
[ ! -s "$tmp/out" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Git failure refused" "src/a.js=a"
add src/a.js "$todo"
bogus=(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.algorithm GIT_CONFIG_VALUE_0=bogus)
env "${bogus[@]}" "$SCAN" origin/main >"$tmp/out" 2>"$tmp/err" && rc=0 || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$tmp/out" ] && rg -q 'git' "$tmp/err" || fail "tracked: exit $rc (stdout: $(cat "$tmp/out"); stderr: $(cat "$tmp/err"))"
printf '%s\n' "$todo" >new.js
env "${bogus[@]}" "$SCAN" origin/main >"$tmp/out" 2>"$tmp/err" && rc=0 || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$tmp/out" ] || fail "untracked: exit $rc (stdout: $(cat "$tmp/out"); stderr: $(cat "$tmp/err"))"

newrepo "Protected files not scanned"
add secrets/x.txt "$todo"
add app/keys.txt "$todo"
for f in .env app/.env.local auth.json k.sops.yaml src/a.js; do mkdir -p "$(dirname "$f")" && printf '%s\n' "$todo" >"$f"; done
scan 1
[ "$(cat "$tmp/out")" = "src/a.js:1: $todo" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Merged hunks numbered right" "src/a.js=a
b
c
d"
git config diff.interHunkContext 5
printf '%s\n' a X b c "$todo" d >src/a.js && git commit -qam edit
scan 1
[ "$(cat "$tmp/out")" = "src/a.js:5: $todo" ] || fail "stdout: $(cat "$tmp/out")"
# Context lines inside a hunk advance the new-file line count.
got="$(. "$(dirname "$SCAN")/../../plan/scripts/common.sh" && printf '%s\n' '+++ f.js' '@@ -2,2 +2,4 @@' '+X' ' b' ' c' '+Y' | added_lines)"
[ "$got" = $'f.js:2: X\nf.js:5: Y' ] || fail "added_lines: $got"

newrepo "Paths with a space or a quote reported as named"
add 'src/a b.js' "$todo"
add 'src/q"x.js' "$todo"
printf '%s\n' "$todo" >'n w.js'
scan 1
[ "$(sort "$tmp/out")" = "$(printf '%s\n' "n w.js:1: $todo" "src/a b.js:1: $todo" "src/q\"x.js:1: $todo" | sort)" ] || fail "stdout: $(cat "$tmp/out")"

newrepo "Renamed file scanned for its changes only" "src/a.js=$todo"
git config diff.renames false
git mv src/a.js src/b.js && git commit -qm move
scan 0
[ ! -s "$tmp/out" ] || fail "stdout: $(cat "$tmp/out")"
# A plain mv, not yet staged, is an untracked file and is scanned whole.
mv src/b.js src/c.js
scan 1
[ "$(cat "$tmp/out")" = "src/c.js:1: $todo" ] || fail "plain mv: $(cat "$tmp/out")"

echo "placeholders.test.sh: ok"
