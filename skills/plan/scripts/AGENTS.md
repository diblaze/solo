<!-- Parent: ../../AGENTS.md -->
# skills/plan/scripts/

## Purpose
The OpenSpec change scripts that `/solo:plan` and `/solo:execute` run: create a change, validate it, set its status, and call the pinned OpenSpec CLI; plus the shared `gh`/`git` scripts that `/solo:plan`, `/solo:investigate`, `/solo:ship`, `/solo:execute` and `/solo:pr-ready` run: read an issue, create the tracking issue, check every commit. `common.sh` is sourced by every change script here and by the `pr-ready` and `map` scripts.

## Key files
| File | Purpose |
| --- | --- |
| common.sh | Shared guard: needs `rg`, moves to the git root, validates slugs and `Issue:` lines; `tracked_clean`, `write` (honours `--dry-run`), `ensure_label` |
| create-issue.sh | On approval: creates the tracking issue from the proposal unless it names one, then sets `Status: approved`; `--dry-run` prints the writes |
| handoff-state.sh | Checks a clean feature branch against origin and verifies a returned commit descends from or equals the sent commit |
| handoff-state.test.sh | Offline handoff and return tests against a local bare origin |
| new-change.sh | Initialises `openspec/` when missing, creates the change, prints its path |
| openspec.sh | Runs OpenSpec 2.1.1: the global binary at that version, else `npx` |
| outcomes.sh | OpenCode only: records delegated attempts in private local state |
| outcomes.test.sh | Offline outcome tests with temporary config and state and a stub `opencode` |
| read-issue.sh | Prints an issue's JSON, then `collaborator <login>` or `outsider <login>` per author; refuses a malformed argument before calling `gh` |
| routes.sh | OpenCode only: lists ordered preferences or picks an installed agent by role, level and label |
| routes.test.sh | Offline routing tests against a temporary install with a stub `opencode` |
| scripts.test.sh | Offline tests with stub `openspec`/`npx` on `PATH` and throwaway repos |
| set-status.sh | Rewrites `Status:` (and `Issue:`) in `proposal.md`; `done` refuses unticked tasks |
| validate-change.sh | Strict validation plus every scenario named by a task |
| verify-commits.sh | Runs a check at every commit in `<base>..HEAD` in a throwaway worktree; names the first failing commit |

## For AI agents
- Tests: `bash skills/plan/scripts/scripts.test.sh`, `bash skills/plan/scripts/routes.test.sh`, `bash skills/plan/scripts/outcomes.test.sh`, `bash skills/plan/scripts/handoff-state.test.sh`.
- Every slug-taking script (`new-change.sh`, `set-status.sh`, `validate-change.sh`, `create-issue.sh`, `fold.sh`) validates its slug with `slug_ok` (`skills/plan/scripts/common.sh:15`).
- `common.sh` drops an inherited `GIT_DIR` unless `GIT_WORK_TREE` is set (`skills/plan/scripts/common.sh:5`); test harnesses unset the git env at the top (`skills/plan/scripts/scripts.test.sh:6`).
- Bump the OpenSpec pin in one place (`skills/plan/scripts/openspec.sh:6`).

## Dependencies
- Internal: `skills/pr-ready/scripts/fold.sh` (tested from `scripts.test.sh`).
- External: `git`, `rg`, `openspec` or `npx`, `jq` for routes and outcomes.
