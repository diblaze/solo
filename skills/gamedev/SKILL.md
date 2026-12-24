---
name: gamedev
description: Places approved game work on a server or GPU workstation, writes game handoff prompts and checks play results, captures and appearance approval. For non-game apps use solo:appdev. Not for planning, implementing or opening a PR.
---

# Game development

## Planning

Read the proposal, specs, design and tasks in `openspec/changes/<slug>/`. If missing or the proposal lacks `Status: approved`, invoke `/solo:plan` with these placement and acceptance roles as inputs. Stop there; write no prompt.

- Tag each group heading `[linux]` (server), `[windows]` (workstation) or `[mac]` before any `(PR n, ~N lines)` tag. Record dependencies.
- Assign each acceptance check to the server, workstation, user or an optional platform. Give user appearance approval and required platform checks their own task boxes. Specify the scenario, expected result and views.
- Take the engine, pinned version and headless, play and capture commands from `AGENTS.md` under `## Coding standard`. Ask for missing inputs rather than guessing.

## Placement

Meet hard platform and tool requirements first: choose the machine that has them regardless of server load. Route GPU, interactive or capture needs the server cannot meet to the equipped workstation without checking server load.

Keep scripts and headless tests on the server even if the workstation is faster. A server-only change needs no handoff. Show assignments and combine workstation groups into as few handoffs as dependencies allow.

## Capacity

Keep clearly light work on the server without a capacity check. For movable heavy or uncertain work such as a full asset import, read local server capacity before placement and again immediately before starting.

Use `nproc`, `uptime`, `free -h` and `df -h .` for processors, load, available memory and disk. Query the GPU only if relevant. Count swap in use as pressure. Read only: no benchmarks or remote probes. Keep readings out of the repository and prompts.

If a reading is missing or fails, state the gap and ask the user where to run the task. Otherwise show placement with a one-line reason. Keep work on the server if it fits beside running services. If it won't fit, do not start it. Offer fewer parallel jobs, a later run or the workstation. Never stop, restart or limit other services.

## Platforms

Treat every additional machine, including a Mac, as unavailable until the user says it is ready; propose no setup. Put deferred optional platform checks in the plan's Non-Goals, outside task boxes. Report unavailable checks as deferred and not run, without blocking completion for optional checks. For a required check that hasn't passed, leave its task open, explain why and block completion.

## Licences

Default to repository commands and engine documentation; propose no installation. For an already installed game or engine skill, check its licence, requested commands and access before use. Require the user's yes for any skill that installs, publishes or reaches another machine.

Commit an asset, font, sound, package or generated file only if its source and licence are known and permit the intended use and distribution in the repository. Otherwise leave it out and report it. With no active engine licence, report dependent checks as not run. Leave activation to the user; never activate, copy or share a licence.

## Handoff

Read `${CLAUDE_SKILL_DIR}/../plan/references/handoff.md` and follow it in both directions. Expand Outbound, Return and Correction into self-contained, copy-paste-ready prompts in fenced blocks addressed to the receiving session. Include applicable game rules, including licence stops.

Use `/solo:execute` with each machine's named groups for implementation. Before sending run `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh`. On return follow the reference through `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh <returned-commit> <sent-commit>` before accepting evidence.

- Outbound: include engine and pinned version, commands, scenario to play, expected result and views to capture. Compare the installed version before opening the project. On mismatch stop, report both versions and do not open, upgrade or convert the project.
- Return: add engine version used, scenario played, result and one capture per requested view. Accept only play and captures from the game running at the returned commit. Share captures outside the repository. Report each missing view and reason; no mock-up or generated image counts.

Finish on the server with `/solo:execute <slug>` without a group restriction for remaining tasks, final check, review and completion. Leave PR and merge to `/solo:pr-ready`.

## Appearance

On the server, present the accepted capture commit and each view, then ask the user to approve how it looks. Keep the task open until an explicit yes covers all requested views. Neither a passing check nor a model's assessment counts as approval. Record the approved commit and views with the task.

For a Correction include the rejected view, observed and expected appearance and views to capture again. Get user approval again on the corrected return.

Recheck after review before completion (execute step 11), before asking to push the PR and again before asking to merge. Run `git diff --stat <captured-commit> HEAD -- ':/' ':(top,exclude)openspec'`. If it fails, stop. For any difference, show the changed files, reopen appearance and propose fresh captures at the new commit. For a done or folded change follow pr-ready's evidence rules. Stop until renewed user approval.
