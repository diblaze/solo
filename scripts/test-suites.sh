#!/usr/bin/env bash
# Runs every offline suite once, two at a time or one with --serial. A failed batch stops the rest.
# Usage: bash scripts/test-suites.sh [--serial]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "$#:${1:-}" in
  0:) width=2 ;;
  1:--serial) width=1 ;;
  *) echo "usage: test-suites.sh [--serial]" >&2; exit 2 ;;
esac

# One pair per line, of similar length so neither waits long. A pair must not share state.
suites=(
  "bash skills/comments/scripts/threads.test.sh" "bash skills/review/scripts/review-md.test.sh"
  "bash skills/issues/scripts/issue.test.sh" "bash skills/execute/scripts/placeholders.test.sh"
  "bash skills/plan/scripts/scripts.test.sh" "bash skills/plan/scripts/outcomes.test.sh"
  "bash skills/plan/scripts/handoff-state.test.sh" "bash tests/suites.test.sh"
  "bash tests/guards.test.sh" "bash skills/map/scripts/check-map.test.sh"
  "bash skills/plan/scripts/routes.test.sh" "bash skills/pr-ready/scripts/open-pr.test.sh"
  "bash skills/execute/scripts/commit-guard.test.sh" "node --test opencode/plugins/*.test.mjs"
  "bash opencode/install.test.sh" "bash skills/review/scripts/editors.test.sh"
  "bash skills/autopilot/scripts/policy.test.sh" "bash skills/autopilot/scripts/run.test.sh"
)

# stop <exit>: end the running suites and their children, then exit. During a launch it only notes
# the exit code: the new suite cannot be signalled until its PID is recorded.
stop() {
  if ((launching)); then pending="$1"; return; fi
  trap '' HUP INT TERM
  local pid
  for pid in "${pids[@]}"; do kill -TERM -- "-$pid" 2>/dev/null || true; done
  # A signal repeated before the trap above makes bash return from `wait` early, with suites running.
  until wait; do :; done
  echo "interrupted: ${batch[*]-}" >&2
  exit "$1"
}
tmp="" pids=() launching=0 pending=0
trap 'stop 129' HUP
trap 'stop 130' INT
trap 'stop 143' TERM
# Set after the others: an EXIT trap set first makes bash catch TERM itself, and a suite that is
# still starting loses it.
trap 'rm -rf "$tmp"' EXIT
tmp="$(mktemp -d)"

for ((i = 0; i < ${#suites[@]}; i += width)); do
  batch=("${suites[@]:i:width}") pids=() failed=0
  set -m # a process group per suite, so stop reaches its children
  for n in "${!batch[@]}"; do
    launching=1
    # Unquoted: splits the command and expands the plugin glob.
    ${batch[n]} </dev/null >"$tmp/$n" 2>&1 &
    pids+=("$!")
    launching=0
    ((pending == 0)) || stop "$pending"
  done
  set +m
  for n in "${!batch[@]}"; do
    rc=0
    wait "${pids[n]}" || rc=$?
    echo "== ${batch[n]}"
    cat "$tmp/$n"
    ((rc == 0)) || { echo "FAIL: ${batch[n]} (exit $rc)" >&2; failed=1; }
  done
  ((failed == 0)) || exit 1
done
