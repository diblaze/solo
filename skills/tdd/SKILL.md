---
name: tdd
description: Red-green-refactor loop with an enforced observed-failure gate. Use when a behavior is worth driving from tests — parsers, money/auth paths, state machines, anything with branches. Does not plan the feature — use solo:plan. Does not restructure existing code without new behavior — use solo:refactor. Does not hunt a bug — use solo:investigate.
argument-hint: <behavior to build>
---

> Bug-fix, first-run and scope rules derived from Test Double's Han (https://github.com/testdouble/han),
> Copyright 2026 Test Double, Inc., MIT License; no-op rule derived from Robert C. Martin's ub-mode
> (https://github.com/unclebob/ub-mode), Copyright (c) 2026 Robert C. Martin, MIT License.
> See `NOTICE` at the repo root.

# TDD

Only for logic with real branching. A one-liner or a wiring change does not get a loop — YAGNI applies to tests too.

## 0. Behavior list
Before any code: list the behaviors as one line each, ordered simplest first (empty/zero/null → one → many → error → boundary). Show the list. It is the todo list for the loop.

## 1. Red — observed failure gate
OpenCode only: before the first test, `git fetch origin <base>` if available (change or repo base without `origin/`), then `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> unknown`. After each inline step, including red before dispatch, run `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> "$OPENCODE_SESSION_ID"`. No parent edits from dispatch through recording. For every child (even read-only or blocked), wait for completion, not the background tool's return, then run `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> <child-sessionID>`.

Write ONE test for the next behavior. Run it. Paste the actual failure output. A test you did not watch fail proves nothing: no failure output, no green step.
Red means the failure comes from the code under test, not an import error, typo or harness problem; the bug's own exception counts. Fix the harness first if so.
For a bug fix the test asserts the correct result, never the error or wrong value the bug gives today, unless raising is the specified behavior; a test that passes before the fix is rewritten.
A test that would still pass if every function returned nothing is thrown out, unless doing nothing is the specified behavior.
A new test that passes on its first run is a stop: say why it passed (the behavior exists, or the test checks the wrong thing) before any code.

## 2. Green
Smallest change that passes, in code the change owns: when the quickest pass edits code outside the approved scope (a shared library or another package outside it), redesign the test or defer the behavior instead. Hardcode if that is genuinely the smallest correct step for this behavior; the next test forces generality. Run the whole file's tests, not just the new one.
A green step big enough to qualify under `/solo:execute` step 4 may go to `solo:implementer` with that recipe; outside a change, the prompt carries the failing test, the allowed paths and the test command. You still write and watch the failing test, and you run the tests yourself before moving on.

## 3. Refactor
Only with the bar green. Deletion over addition. No abstraction until a third case demands it. Re-run after every edit.

Repeat 1-3 per behavior. Stop when the list is done — not when the code "feels" done.

## Stack
Read the repo's `AGENTS.md` `## Coding standard` first (written by `/solo:standard`) — it names the runner, the check command, and the skip policy. No such section → the lockfile is law (`uv.lock` → `uv run pytest -q`, `pnpm-lock.yaml` → `pnpm test`, `yarn.lock` → `yarn test`, `package-lock.json` → `npm test`, `go.mod` → `go test ./...`, `pubspec.yaml` → `flutter test`), and suggest running `/solo:standard` afterwards.
Framework idiom questions go to Context7, not memory. Test the public surface; no mocks for code you own, stubs only at the trust boundary (network, clock, filesystem).

## Done
Report: behaviors covered, the one command that runs them, and any behavior deliberately left untested with the reason. Placeholders (`test.skip`, `.only`, empty assert) are blockers, not notes.
