#!/usr/bin/env bash
# Offline handoff round trip against a local bare origin.
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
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
[ "$out" = "feat/turn $sent" ] || fail "$out"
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
echo "handoff-state tests passed"
