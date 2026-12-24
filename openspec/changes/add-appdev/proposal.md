# Proposal

Status: approved
Issue: diblaze/solo#54

## Why
Most app work runs fine on a Linux server, but some checks need a screen, a GPU, a heavy emulator or Apple's tools. Today the split is decided by feel and retyped by hand, and nothing ties what was seen on screen to an exact commit.

## What Changes
- Add `/solo:appdev` (`@solo-appdev` in OpenCode): places each task group of a web, mobile or desktop app change on the machine that needs it and carries the work between machines through Solo's gates
- Linux is the default, for ordinary UI code and headless checks too. Windows takes running UI, GPU and heavy emulator work. Apple-only work waits for a Mac the user has called ready
- A heavy or uncertain task is placed after a read-only look at the current machine's free capacity, without disturbing other services on it
- UI work starts from a committed API contract and synthetic fixtures, and reports evidence from the running app per target. Deferred checks are never reported as passed
- Add a machine handoff that any skill can share: a read-only commit check and outbound, return and correction prompts
- `/solo:execute` accepts named task groups and leaves the others open for the next machine

## Capabilities
### New Capabilities
- `machine-handoff`: verified commits, one writer, prompts, separate approvals, reported models, turns limited to named groups. Holds nothing about apps
- `app-development`: machine placement, targets, contract and fixtures, UI evidence
### Modified Capabilities

## Impact
- New: `skills/appdev/SKILL.md`, `skills/plan/scripts/handoff-state.sh` and its test, `skills/plan/references/handoff.md`, `evals/appdev/`, `not-appdev.md` graders in `evals/plan`, `evals/execute` and `evals/pr-ready`.
- Edited: `skills/execute/SKILL.md` (step 2), `tests/guards.test.sh`, `opencode/install.test.sh`, `lefthook.yml`, `.github/workflows/ci.yml`, `AGENTS.md`, `README.md`, `skills/AGENTS.md`, `skills/plan/scripts/AGENTS.md`, `evals/run.sh` (count comment), skill lists in `.claude-plugin/plugin.json` and `marketplace.json` (not `version`).
- `opencode/install.sh` is unchanged. No new dependency, config key or migration.
- Ordering: this change lands first, on `main` without a game skill. The planned `add-gamedev` depends on it and reuses `machine-handoff` (design.md, Decisions).
- Estimate: about 560 changed lines, one PR.
