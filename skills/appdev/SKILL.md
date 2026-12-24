---
name: appdev
description: Places work for web, mobile and desktop apps, not games (use solo:gamedev). Use to split an approved change between a Linux server, a Windows workstation and an optional Mac, write handoff prompts or check returned UI evidence. Not for planning a feature, implementing it or opening a PR.
---

# App development

## Approval

Read `openspec/changes/<slug>/` (proposal, specs, design and tasks). If the change is missing or `proposal.md` lacks `Status: approved`, invoke `/solo:plan` with the targets and machine placement needs. Stop there; write no prompt.

For a split request, show the group assignments and dependencies. Don't start implementation or open a PR. Keep the approved task order and PR boundaries. Use one machine tag per group heading, `[linux]`, `[windows]` or `[mac]`, before any `(PR n, ~N lines)` tag.

## Placement

First satisfy hard platform and tool requirements. Otherwise prefer Linux, even if the workstation is faster.

- Linux: backend, ordinary UI code and headless tests, no handoff. Keep UI code and its headless tests in one slice. If Linux cannot run a backend group, ask the user before moving it to Windows; only move it on request.
- Windows: visible interactive UI, GPU rendering, supported heavy emulators and Windows-only tools. Batch checks into one Windows turn unless a group depends on later Linux work.
- Until the user says the Mac is ready, defer Apple-only checks; no setup. Give a ready Mac only builds and tests that require Apple's tools.

## Capacity

Run small headless checks on Linux without a capacity check. For heavy or uncertain work, check the current machine only at placement time. On Linux read `nproc`, `uptime`, `free -h` and `df -h .` for processors, load, available memory and disk. Count swap in use as pressure. Query the GPU only for jobs that use it.

Show locally what is free and why it supports the choice. For movable work such as an emulator supported on both machines, keep it on Linux if it fits beside running services. If it does not fit, use Windows subject to the backend rule above. Have the workstation check locally and return any limits on the work. Read only: no benchmarks, no remote probes. Keep hardware details out of the repository and prompts.

Limit parallelism; never stop, restart or reconfigure services. If a heavy backend build won't fit, do not start it. Offer fewer parallel jobs, a later run or Windows for this change.

## Targets

List the approved targets and which checks the plan requires. Take build, run and test commands from `AGENTS.md` under `## Coding standard`. If a command is missing, ask the user and point to `/solo:standard`; never guess a framework command.

At the split, list each deferred optional check in `tasks.md` as a plain `Deferred: <check>, <reason>` note outside machine groups, not a checkbox. Replace any existing box for it with the note; never tick an unrun check.

Report each target check as passed, failed, not run or deferred. An optional check marked deferred does not block completion. For any required check that has not passed, leave its task open, explain why and block completion. A narrow browser window or Android run cannot prove iOS: report an unchecked iOS target as not run or deferred.

## Contract and fixtures

For UI that calls a backend, require the handoff commit to contain the API contract, fixtures and a passing headless check that the fixtures match the contract. Run that check at this commit. If anything is missing or fails, name it and write no outbound prompt.

Include the paths and check in the prompt. Tell the receiver to return a mismatch as a finding and change neither the contract nor the backend. With no backend, state “no contract applies” and continue.

Exclude secrets, credentials, production data and real user data from fixtures, prompts and captures. Reject unsafe fixtures and replace them with synthetic data before committing or handing over.

## Evidence

Count a UI pass only from the app running on the named target at the returned commit. Extend the Return template for each UI check: commit, target and version, command, steps taken, result and a capture from that run. Share the capture outside the repository. If the app cannot start or the capture is missing, report not run or failed with the reason; no mock-up or generated image counts.

If later work, including a review fix, changes code covered by a pass, reopen the affected target checks before marking the change done. Stop completion for required checks and send the new verified commit back for a rerun with fresh evidence.

## Handoff

Read `${CLAUDE_SKILL_DIR}/../plan/references/handoff.md`. Follow its rules for every turn, including push approval, one writer and reported editor evidence. Fill its Outbound, Return and Correction templates as self-contained prompts in fenced blocks. Include the repository, target commands, contract, data, capacity and evidence rules the receiver needs.

1. For implementation turns, use `/solo:execute` scoped to the named groups for that machine. Leave the final Check group and completion to the server. For a check-only turn, specify no edits or ticks on the receiver; return the unchanged sent commit with results.
2. Before sending, run `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh`. Use the verified branch and commit in the prompt.
3. Reject a check-only return with a different commit. Follow the reference's return checks and fast-forward, then run `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh <returned-commit> <sent-commit>`. On refusal stop and follow the reference's local LFS recovery or read-only reconciliation instructions as appropriate. Inspect the changes and evidence; only the server ticks check-only tasks after accepting their results.
4. Once all turns are back and required targets have passed, finish on the Linux server with `/solo:execute <slug>` without a group restriction for the final check, review and completion. Apply the evidence rule again after review and before execute step 11. Leave the PR and separate merge approval to `/solo:pr-ready`.
