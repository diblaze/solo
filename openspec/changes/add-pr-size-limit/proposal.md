# Proposal

Status: approved
Issue: diblaze/solo#39

## Why
PRs grow to thousands of changed lines because the only split rule counts slices ("more than about five"), and a 3-slice change never trips it. The owner wants PRs of roughly 500–800 changed lines, stacked when a change is bigger.

## What Changes
- Opening a PR is refused when it has more than 800 counted changed lines and the body has no `Oversize: <reason>` line. Plan files, lockfiles, `linguist-generated` paths and binary files do not count.
- The planner estimates size and, above 800 lines, tags each task group heading with its PR (`(PR n, ~N lines)`).
- Execute builds each PR on its own branch, based on the previous PR's branch. Each PR goes through pr-ready when its groups are done. The spec fold rides in the last PR.
- pr-ready drops the "more than about five slices" rule and uses the line limit instead.

## Capabilities
### New Capabilities
- `pr-stack`: splitting a change into stacked PRs, one branch per PR, with the spec fold in the last PR
### Modified Capabilities
- `pr-open`: adds a requirement that the PR size stays within the limit

## Impact
`skills/pr-ready/scripts/open-pr.sh` and its test; skill text in `agents/planner.md`, `skills/plan/SKILL.md`, `skills/execute/SKILL.md`, `skills/pr-ready/SKILL.md`, `skills/ship/SKILL.md`; `tests/guards.test.sh`; `README.md` and `skills/pr-ready/scripts/AGENTS.md`. No new script, dependency or config key. This change is about 150 counted lines, so it ships as one PR.
