# Proposal

Status: approved
Issue: none

## Why
In OpenCode the reviewer is picked from the orchestrating session's model, but the edits often come from an implementer on the other family. A Claude session that delegates to a GPT implementer then gets a GPT reviewer, and the report calls that an other-family review.

## What Changes
- In OpenCode, each skill that edits code records which models made the edits: delegated, inline, and inline after a failed delegation. Edits nobody recorded count as unknown.
- The reviewer comes from the family that did not edit: only GPT edits get Claude, only Claude edits get GPT.
- **BREAKING** (OpenCode) Edits by both families, by an unknown model, or a reviewer sharing an editor's family now stop and ask before the review counts. Until now an unknown family silently kept the default reviewer.
- After the review, the reviewer's actual model, outcome and findings are read from its session. A failed, empty or unverifiable review never counts as independent.
- Unchanged: a repository's named reviewer, the raised effort for large diffs, and Claude Code.

## Capabilities
### New Capabilities
- `editor-evidence`: which models edited a branch in OpenCode, how that is recorded, and when it is unknown
### Modified Capabilities
- `cross-family-review`: the reviewer is picked by the editors' families instead of the session's; overlap needs approval; the reviewer's session is verified

## Impact
- New `skills/review/scripts/editors.sh` and its test, registered in `lefthook.yml`, `.github/workflows/ci.yml` and the `AGENTS.md` test list.
- Skill text: execute, slop, review, pr-ready, comments, tdd, refactor, map, ship. `tests/guards.test.sh`, `README.md`, `skills/AGENTS.md`.
- No new dependency: `git`, `jq` and the `opencode` CLI are already needed. No installer change. Users rerun the installer to update.
- Estimate: about 550 changed lines, one PR.
