#!/usr/bin/env bash
# Offline handoff round trip against a local bare origin.
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
# Keep the host's LFS filters and hooks out of the fixtures.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/handoff-state.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git init -q --bare -b trunk "$tmp/origin"
git init -q -b trunk "$tmp/repo"
cd "$tmp/repo"
git config user.email t@example.test
git config user.name t
git config commit.gpgsign false
git remote add origin "$tmp/origin"
echo start >file
git add file
git commit -qm start
git push -q origin trunk
git checkout -qb feat/turn
git commit -q --allow-empty -m sent
git push -q origin feat/turn
sent="$(git rev-parse HEAD)"

fail() { echo "FAIL [$case]: $*" >&2; exit 1; }
run() {
  local want="$1" rc=0; shift
  out="$(bash "$script" "$@" 2>"$tmp/err")" || rc=$?
  [ "$rc" -eq "$want" ] || fail "exit $rc, want $want: $(cat "$tmp/err")"
  [ "$rc" -eq 0 ] || [ -z "$out" ] || fail "unexpected output: $out"
}
refuse() {
  local reason="$1"; shift
  run 1 "$@"
  rg -qF "$reason" "$tmp/err" || fail "expected $reason: $(cat "$tmp/err")"
}

case="Clean pushed commit handed out"
run 0
[ "${out%%$'\n'*}" = "feat/turn $sent" ] || fail "$out"
[ "$(git rev-parse HEAD)" = "$sent" ] && [ -z "$(git status --porcelain)" ] || fail "checkout changed"

case="Dirty tree refused"
echo edit >>file
refuse file
git add file
refuse file
git restore --staged --worktree file
mkdir extra
touch extra/new
git config status.showUntrackedFiles no
refuse extra/new
rm extra/new
mkdir "$tmp/bin"
REAL_GIT="$(command -v git)"
export REAL_GIT REMOTE_LOG="$tmp/remote.log"
cat >"$tmp/bin/git" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == status && -n "${FAIL_STATUS:-}" ]]; then exit 128; fi
if [[ "$1" == ls-remote ]]; then echo called >>"$REMOTE_LOG"; fi
if [[ "$1" == lfs ]]; then shift; exec git-lfs "$@"; fi
if [[ "$1" == "${FAIL_GIT:-}" ]]; then exit 128; fi
exec "$REAL_GIT" "$@"
EOF
chmod +x "$tmp/bin/git"
export PATH="$tmp/bin:$PATH"
FAIL_STATUS=1 refuse "git status"

case="Unpushed commit refused"
git checkout -qb feat/missing
git push -q origin HEAD:refs/heads/other/refs/heads/feat/missing
refuse "remote does not hold"
git checkout -q feat/turn
git commit -q --allow-empty -m returned
returned="$(git rev-parse HEAD)"
refuse "remote does not hold"
refuse "remote does not hold" "$returned" "$sent"
git push -q origin feat/turn

case="Unreachable remote refused"
git remote rename origin away
refuse "remote could not be checked"
git remote add origin "$tmp/missing"
refuse "remote could not be checked"
git remote remove origin
git remote rename away origin

case="Single fetch and push URLs may spell the same repository differently"
git remote set-url --push origin "$tmp/origin/"
run 0
run 0 "$returned" "$sent"

case="Multiple destinations refused"
git remote set-url --add origin "$tmp/other"
refuse "ambiguous origin"
git config --unset remote.origin.url 'other$'
git remote set-url --push --add origin "$tmp/other"
refuse "ambiguous origin"
git config --unset-all remote.origin.pushurl

case="Unfit branch refused"
git checkout -q trunk
refuse "feature branch"
git checkout -q --detach
refuse "feature branch"
git checkout -q feat/turn

case="Returned commit accepted"
run 0 "$returned" "$sent"
[[ "$out" == *returned* && "$out" != *sent* ]] || fail "$out"

case="Check-only return accepted"
run 0 "$returned" "$returned"
[[ "$out" == *"no commits added"* ]] || fail "$out"

case="Stale or unrelated return refused"
refuse "checkout" "$sent" "$sent"
git checkout -qb other trunk
git commit -q --allow-empty -m unrelated
other="$(git rev-parse HEAD)"
git checkout -q feat/turn
refuse "descendant" "$returned" "$other"
refuse "commit" "$returned" "$(git rev-parse 'HEAD^{tree}')"

case="Malformed commit refused"
: >"$REMOTE_LOG"
run 2 "$returned"
run 2 "$returned" "$sent" extra
run 2 "${returned:0:8}" "$sent"
run 2 "$returned" "${sent:0:8}"
run 2 --help "$sent"
run 2 "$returned" --help
run 2 "$returned" "${sent}0"
[ ! -s "$REMOTE_LOG" ] || fail "contacted remote"

export LFS_LOG="$tmp/lfs.log"
cat >"$tmp/bin/git-lfs" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "$*" >>"$LFS_LOG"
[[ ${LFS_MODE:-missing} != missing ]] || exit 127
[[ "$*" == ls-files ]] || exit 2
[[ "$LFS_MODE" != empty ]] || exit 0
printf '0123456789 * art/first.bin\n'
case "$LFS_MODE" in
  pointer) printf 'abcdef0123 - art/second file.bin\n' ;;
  full|error) printf 'abcdef0123 * art/second file.bin\n' ;;
  partial) exit 0 ;;
esac
[[ "$LFS_MODE" != error ]]
EOF
chmod +x "$tmp/bin/git-lfs"

case="Repository without LFS needs no LFS tool"
mkdir art
printf '*.bin filter=lfs\n' >.gitattributes
printf '*.bin -filter\n' >art/.gitattributes
echo plain >art/ignored.bin
: >empty.bin
ln -s file link.bin
printf -v pointer 'version https://git-lfs.github.com/spec/v1\noid sha256:%064d\nsize 128\n' 1
ln -s "$pointer" art/pointer-link
git add .gitattributes art empty.bin link.bin
git commit -qm plain
git push -q origin feat/turn
plain="$(git rev-parse HEAD)"
run 0
[ "$out" = "feat/turn $plain"$'\nlfs: no' ] || fail "$out"
run 0 "$plain" "$sent"
[[ $out == *$'\nlfs: no' ]] || fail "$out"

case="Indexed symlinks checked out as files need no LFS tool or pointer check"
git config core.symlinks false
rm link.bin art/pointer-link
git restore link.bin art/pointer-link
[[ -f link.bin && -f art/pointer-link ]] || fail "expected plain files"
run 0
[[ $out == *$'\nlfs: no' ]] || fail "$out"
run 0 "$plain" "$sent"
[[ $out == *$'\nlfs: no' ]] || fail "$out"
[ ! -s "$LFS_LOG" ] || fail "called git-lfs"
case="Repository without LFS needs no LFS tool"
rm empty.bin
refuse empty.bin
refuse empty.bin "$plain" "$sent"
: >empty.bin
FAIL_GIT=ls-files refuse "LFS"
FAIL_GIT=check-attr refuse "LFS"

case="Missing LFS content refused"
printf 'first.bin filter=lfs\nsecond* filter=lfs\n' >>art/.gitattributes
echo first >art/first.bin
echo second >"art/second file.bin"
git add art
git commit -qm assets
git push -q origin feat/turn
assets="$(git rev-parse HEAD)"
for mode in send return; do
  args=()
  if [ "$mode" = return ]; then args=("$assets" "$plain"); fi
  refuse "git-lfs" "${args[@]}"
  LFS_MODE=pointer refuse "art/second file.bin" "${args[@]}"
  LFS_MODE=empty refuse "art/first.bin" "${args[@]}"
  LFS_MODE=partial refuse "art/second file.bin" "${args[@]}"
  LFS_MODE=error refuse "LFS" "${args[@]}"
  LFS_MODE=full run 0 "${args[@]}"
  [[ $out == *$'\nlfs: yes' ]] || fail "$out"
done
[ "$(git rev-parse HEAD)" = "$assets" ] && [ -z "$(git status --porcelain)" ] || fail "checkout changed"

# A checked-in pointer still needs content even if its attribute was removed.
printf '%s' "$pointer" >"art/ignored.bin"
git add art/ignored.bin
git commit -qm pointer
git push -q origin feat/turn
LFS_MODE=full refuse "art/ignored.bin"
LFS_MODE=full refuse "art/ignored.bin" "$(git rev-parse HEAD)" "$assets"
echo "handoff-state tests passed"
