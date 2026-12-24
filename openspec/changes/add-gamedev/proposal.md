# Proposal

Status: approved
Issue: diblaze/solo#55

## Why
Some game work needs a machine with a GPU to play and look at it, while planning, much of the code, headless checks and review fit on a server. The planned `add-appdev` change adds a shared handoff between machines; games also need engine versions, play evidence, approval of looks, LFS files and asset licences.

## What Changes
- Add `/solo:gamedev` (`@solo-gamedev` in OpenCode): an engine-agnostic skill that places the task groups of an approved game change and fills the shared handoff prompts with what a game needs
- Tasks stay on the server unless a platform, tool, GPU, interactive, capture or heavy need sends them to the workstation; heavy or uncertain ones read the server's current capacity first, and other services there are left alone
- The user approves appearance from real captures of a named commit; a later change to the game makes that approval stale
- Checks for a platform with no ready machine (Apple by default) are listed as deferred, and block completion only when the plan requires them
- Installed game or engine skills are used when present, never installed; assets and packages need a known licence before they are committed
- The shared handoff check also refuses a commit whose Git LFS files are missing
- Trigger eval for the new skill, with zero-call guards against its neighbours, `/solo:appdev` included

## Capabilities
### New Capabilities
- `game-development`: task placement and capacity, engine version, play evidence, appearance approval, platform deferral, engine skills, licences
### Modified Capabilities
- `machine-handoff` (planned, created by `add-appdev`): adds the requirement "LFS content travels with the commit"; its other requirements are reused unchanged

## Impact
- **Stacked on `add-appdev`** (diblaze/solo#54): the pull request's base is `feat/appdev`, at its verified, reviewed and spec-folded tip. No edit before task 1.1 passes. Both pull requests are open for preview before any merge, and `add-appdev` merges first.
- New: `skills/gamedev/SKILL.md`, `evals/gamedev/`, `not-gamedev.md` graders in `evals/plan`, `evals/execute`, `evals/pr-ready` and `evals/appdev`.
- Edited, planned by `add-appdev`: `skills/plan/scripts/handoff-state.sh` and its test, `skills/plan/references/handoff.md`, the description in `skills/appdev/SKILL.md`.
- Edited, on `main` today: `tests/guards.test.sh`, `README.md`, `skills/AGENTS.md`, `evals/run.sh` (count comment), the skill lists in `.claude-plugin/plugin.json` and `marketplace.json` (not `version`).
- `skills/execute/SKILL.md`, `opencode/install.sh`, hooks and CI are unchanged. `git-lfs` is needed only for a repository that uses it. No migration.
- Estimate: about 270 changed lines ahead of `feat/appdev`, one PR.
