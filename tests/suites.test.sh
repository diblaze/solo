#!/usr/bin/env bash
# Offline tests for scripts/test-suites.sh: stub `bash` and `node` on a closed PATH, so no real suite runs.
# Usage: bash tests/suites.test.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
runner=scripts/test-suites.sh
[[ -f "$runner" ]] || { echo "missing $runner" >&2; exit 1; }
tmp="$(mktemp -d)"
# The runner under test puts its suites in their own process groups, and they use $tmp. When this suite
# is interrupted, end that runner and wait for it before the EXIT trap removes $tmp. A repeated signal
# makes bash return from `wait` early, so ignore more of them and wait again.
trap 'trap "" HUP INT TERM; kill -TERM "${!-}" 2>/dev/null || :; until wait; do :; done; exit 143' HUP INT TERM
trap 'rm -rf "$tmp"' EXIT
bin="$tmp/bin"
mkdir "$bin" "$tmp/active" "$tmp/t"
# SUITES_LOG: where the nested case below watches the stubs of the copy it runs.
export LC_ALL=C TMPDIR="$tmp/t" LOG="${SUITES_LOG:-$tmp/log}" PEAK="$tmp/peak" ACTIVE="$tmp/active" FAIL="" HOLD=0.05
for t in cat dirname mktemp rm sleep; do ln -s "$(type -P "$t")" "$bin/$t"; done

# Each stub suite logs its command, waits for PEERS arrivals (10 s at most), counts the running
# suites, then fails when $FAIL holds [its command] or runs on for $HOLD seconds.
{ echo "#!$BASH"; cat <<'STUB'; } >"$bin/bash"
cmd="${0##*/} $*" me="$ACTIVE/$$"
trap 'rm -f "$me"' EXIT
# Logs a clean end only while its fixtures still exist.
trap 'wait; sleep 0.2; [[ ! -e "$me" ]] || echo "$cmd" >>"$LOG.terminated"; exit 143' TERM
: >"$me"
echo "$cmd" >>"$LOG"
mapfile -t seen <"$LOG"
for ((i = 0; ${#seen[@]} % PEERS && i < 200; i++)); do sleep 0.05; mapfile -t seen <"$LOG"; done
((${#seen[@]} % PEERS == 0)) || { echo "no peer for $cmd" >&2; exit 9; }
active=("$ACTIVE"/*)
echo "${#active[@]}" >>"$PEAK"
[[ "$FAIL" != *"[$cmd]"* ]] || { echo "broke: $cmd" >&2; exit 7; }
if [[ -n "${GATE:-}" ]]; then
  # The suite is ready once its child is: neither starts another process before it blocks.
  (
    trap 'echo "child of $cmd" >>"$LOG.terminated"; exit' TERM
    echo "$cmd" >>"$LOG.ready"
    read -r -t 30 _ <>"$GATE"
  ) &
  wait
  exit 9
else
  sleep "$HOLD"
fi
STUB
chmod +x "$bin/bash"
ln -s bash "$bin/node"
mkfifo "$tmp/gate"

# Read by the runner through BASH_ENV: its first command after launch number $AT, so before it can
# act on that launch, waits until the suite is ready and sends the runner TERM. It also notes the
# signals that a child of the runner still catches (Linux only).
cat >"$tmp/hook" <<'HOOK'
unset BASH_ENV
last_pid="" launches=0
at_launch() {
  [[ "${!-}" != "$last_pid" ]] || return 0
  last_pid="$!"
  ((++launches == AT)) || return 0
  local t ready
  for ((t = 0; t < 200; t++)); do
    mapfile -t ready <"$LOG.ready"
    ((${#ready[@]} < AT)) || break
    sleep 0.05
  done
  (
    me=$BASHPID
    while read -r t ready; do [[ "$t" != SigCgt: ]] || echo "$ready" >"$LOG.caught"; done <"/proc/$me/status"
  ) 2>/dev/null || :
  kill -TERM $$
}
trap at_launch DEBUG
HOOK

suites=(
  "bash skills/plan/scripts/scripts.test.sh"
  "bash skills/plan/scripts/routes.test.sh"
  "bash skills/plan/scripts/outcomes.test.sh"
  "bash skills/plan/scripts/handoff-state.test.sh"
  "bash skills/pr-ready/scripts/open-pr.test.sh"
  "bash tests/guards.test.sh"
  "bash skills/map/scripts/check-map.test.sh"
  "bash skills/issues/scripts/issue.test.sh"
  "bash skills/execute/scripts/commit-guard.test.sh"
  "bash skills/execute/scripts/placeholders.test.sh"
  "bash skills/comments/scripts/threads.test.sh"
  "bash skills/review/scripts/review-md.test.sh"
  "bash skills/review/scripts/editors.test.sh"
  "bash skills/autopilot/scripts/policy.test.sh"
  "bash skills/autopilot/scripts/run.test.sh"
  "bash opencode/install.test.sh"
  "node --test $(echo opencode/plugins/*.test.mjs)"
  "bash tests/suites.test.sh"
)

fail() { echo "FAIL: $case: $*" >&2; cat "$tmp/out" >&2; exit 1; }
settled() { [[ -z "$(find "$ACTIVE" "$TMPDIR" -mindepth 1)" ]] || fail "left a running suite or a temp file"; }
fresh() { for f in "$LOG" "$LOG.ready" "$LOG.terminated" "$PEAK"; do : >"$f"; done; }
# run <1|2>: the runner in serial or paired mode; output in $tmp/out, exit code in $rc.
run() {
  local mode=()
  (($1 == 2)) || mode=(--serial)
  fresh
  rc=0
  # In the background: bash runs no trap while it waits for a foreground command.
  PEERS="${PEERS:-$1}" PATH="$bin" "$BASH" "$runner" "${mode[@]}" >"$tmp/out" 2>&1 &
  wait "$!" || rc=$?
  settled
}
# launched <command…>: exactly these ran, once each.
launched() { diff <(printf '%s\n' "$@" | sort) <(sort "$LOG") >&2 || fail "wrong suites launched"; }

# interrupted <count>: TERM ended the first <count> suites and their children, and no other suite ran.
interrupted() {
  local suite both=()
  for suite in "${order[@]:0:$1}"; do both+=("$suite" "$suite"); done
  ((rc == 143)) || fail "exit $rc, want 143"
  launched "${order[@]:0:$1}"
  diff <(printf '%s\nchild of %s\n' "${both[@]}" | sort) <(sort "$LOG.terminated") >&2 ||
    fail "each suite and its child must receive TERM"
  settled
}
# cancel <kill target> <times>: TERM once two suites are ready, sent <times> times in a row; the exit
# code of the job started last in $rc.
cancel() {
  local n pid=$!
  for ((n = 0; n < 200; n++)); do (($(wc -l <"$LOG.ready") < 2)) || break; sleep 0.05; done
  rc=0
  for ((n = 0; n < $2; n++)); do kill -TERM -- "$1" 2>/dev/null || break; done
  wait "$pid" || rc=$?
}

# nested <-|""> <times>: cancel a copy of this suite inside its first nested batch, through its process
# group (-), as the runner does, or the suite alone.
nested() {
  fresh
  set -m
  SUITES_LOG="$LOG" GATE="$tmp/gate" "$BASH" tests/suites.test.sh >"$tmp/out" 2>&1 &
  set +m
  cancel "$1$!" "$2"
  interrupted 2
}

coverage() {
  local width args
  case="Same coverage in both modes"
  for width in 2 1; do
    run "$width"
    ((rc == 0)) || fail "exit $rc at width $width"
    launched "${suites[@]}"
    [[ "$(sort -n "$PEAK" | tail -n 1)" == "$width" ]] || fail "peak is not $width"
  done
  mapfile -t order <"$LOG" # the serial run came last

  case="Unsupported mode"
  : >"$LOG"
  for args in --fast --serial=1 "--serial --serial"; do
    # shellcheck disable=SC2086 # one case passes two arguments
    ! PEERS=1 PATH="$bin" "$BASH" "$runner" $args >"$tmp/out" 2>&1 || fail "accepted $args"
    [[ ! -s "$LOG" ]] || fail "$args launched a suite"
  done

  case="Hooks and CI call the runner"
  [[ "$(rg -cx ' +run: bash scripts/test-suites\.sh' lefthook.yml)" == 2 ]] || fail "lefthook.yml"
  [[ "$(rg -cx ' +run: bash scripts/test-suites\.sh' .github/workflows/ci.yml)" == 1 ]] || fail "ci.yml"
  ! rg -n '\.test\.(sh|mjs)' lefthook.yml .github/workflows/ci.yml || fail "a suite is listed outside the runner"
}

# stops <width> <count> <index…>: the suites at these places fail, and only the first <count> ran.
stops() {
  local width="$1" count="$2" i
  shift 2
  FAIL="$(for i; do printf '[%s]' "${order[i]}"; done)"
  HOLD=0.3 run "$width"
  FAIL=""
  ((rc != 0)) || fail "passed with a failing suite"
  launched "${order[@]:0:count}"
  for i; do
    rg -qxF "broke: ${order[i]}" "$tmp/out" || fail "no diagnostics for ${order[i]}"
    rg -qxF "FAIL: ${order[i]} (exit 7)" "$tmp/out" || fail "${order[i]} not named"
  done
  [[ "$(rg -c '^FAIL: ' "$tmp/out")" == "$#" ]] || fail "named a suite that passed"
}

failures() {
  local width n count
  case="A suite fails"
  stops 2 2 0
  stops 2 2 1
  stops 2 4 2 3
  stops 1 3 2

  case="A suite fails: missing command"
  rm "$bin/node"
  for n in "${!order[@]}"; do [[ "${order[n]}" != node* ]] || break; done
  for width in 2 1; do
    PEERS=1 run "$width"
    ((rc != 0)) || fail "passed without node"
    count=$(((n / width + 1) * width))
    mapfile -t ran < <(printf '%s\n' "${order[@]:0:count}" | rg -v '^node ')
    launched "${ran[@]}"
    rg -q 'node: .*not found' "$tmp/out" || fail "no diagnostics"
    rg -q '^FAIL: node --test .* \(exit 127\)$' "$tmp/out" || fail "node suite not named"
  done

  # Sent again before the first TERM is handled, it must not cut the wait for the suites short.
  for n in 1 100; do
    case="Interrupted batch: TERM x$n"
    fresh
    GATE="$tmp/gate" PEERS=2 PATH="$bin" "$BASH" "$runner" >"$tmp/out" 2>&1 &
    cancel "$!" "$n"
    interrupted 2
  done

  case="Interrupted batch: inside this suite's own runner"
  nested - 1
  nested "" 1
  nested - 100

  case="Interrupted batch: before the runner records a launch"
  for n in 1 2; do
    BASH_ENV="$tmp/hook" AT="$n" GATE="$tmp/gate" PEERS=1 run 2
    interrupted "$n"
  done

  case="Interrupted batch: before the suite replaces its shell"
  # Until then it has the handlers a child restores. If bash's own TERM handler is one, TERM is lost.
  [[ ! -r /proc/self/status ]] || ((!(0x$(<"$LOG.caught") & 0x4000))) || fail "a child of the runner catches TERM"
}

coverage
failures
echo "suites.test.sh: ok"
