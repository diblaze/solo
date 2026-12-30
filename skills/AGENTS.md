<!-- Parent: ../AGENTS.md -->
# skills/

## Purpose
One folder per `/solo:*` skill. Each holds a `SKILL.md` (frontmatter `name` and `description`, then the steps) and, where a step needs a CLI, a `scripts/` folder that the skill runs by its exact `${CLAUDE_SKILL_DIR}` path; read-only calls are listed in `allowed-tools`. The gate skills chain as plan, execute, review, pr-ready; the rest are helpers called inside or around those gates.

## Key files
| File | Purpose |
| --- | --- |
| adr/ | Architecture decision record into `docs/adr/` |
| appdev/ | App task placement, machine handoffs through `plan/`, UI evidence per target |
| gamedev/ | Game task placement, machine handoffs through `plan/`, play evidence and appearance approval |
| autopilot/ | Opt-in unattended run up to verified commits or an unreviewed draft pull request with a playable build: the user's policy (`scripts/policy.sh`), the run's private record (`scripts/run.sh`) and the build it sources (`scripts/build.sh`) |
| brainstorm/ | Options landscape before a plan: three to five approaches and a pick |
| comments/ | Triage, fix, reply to and resolve PR review threads through `scripts/threads.sh` |
| docs/ | README, feature or API docs from codebase evidence |
| execute/ | Gate 2: implement an approved OpenSpec change, review, commit |
| gap-analysis/ | Compare what exists against what was specified |
| issues/ | GitHub issue and milestone upkeep through `scripts/issue.sh` |
| investigate/ | Evidence-first root-cause hunt; emits a fix plan |
| map/ | Per-directory AGENTS.md map, checked by `scripts/check-map.sh` |
| plan/ | Gate 1: write the plan in the session or through the planner; holds the shared change scripts |
| pr-ready/ | Pre-PR gate: slop, review, fold specs, open the PR |
| refactor/ | Behavior-preserving restructuring |
| research/ | Sourced answer to an open question, ending on a recommendation |
| review/ | Gate 3: review with base `REVIEW.md` rules (`scripts/review-md.sh`); in OpenCode, record editors, route and verify reviewers (`scripts/editors.sh`) |
| ship/ | Whole pipeline in one command |
| slop/ | Deletion-first cleanup of AI slop |
| standard/ | Root AGENTS.md `## Coding standard` |
| tdd/ | Red-green-refactor with an observed-failure gate |
| writer/ | Rewrite or review prose for people; docs, adr and pr-ready call it |

## For AI agents
- Test: `lefthook run pre-push --all-files`.
- Skills run CLI steps through scripts (their own or `plan/scripts/`), never retyped commands (`skills/plan/SKILL.md:12`, `skills/execute/SKILL.md:50`).
- Skill text is guarded by `tests/guards.test.sh`; a reworded rule may need its case updated there (`tests/guards.test.sh:2`).

## Dependencies
- Internal: `agents/` (subagents the skills dispatch), `openspec/` (changes the gate skills read and fold).
- External: `git`, `gh`, `rg`, OpenSpec 2.1.1 (`skills/plan/scripts/openspec.sh:6`).
