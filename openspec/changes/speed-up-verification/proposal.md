# Proposal

Status: approved
Issue: diblaze/solo#61

## Why
Solo checks out the tip before checking the oldest commit and runs the same 15 test commands serially in both hooks and CI (E2, E4). Reduce that work and overlap long checks with read-only preparation without weakening the release gates (E1, E3, E6).

## What Changes
- Start verification at the oldest commit and reject results if either end of the range moves (E2).
- Run Solo's independent suites two at a time, with a serial comparison mode and a measured speed check (E4, E7).
- Let the main session prepare reports during isolated checks, then require current results before proceeding. Keep full reviews and separate write approvals (E3, E5, E6).
- Require the approved base and head commit IDs when opening or merging a PR. Push the approved commit and require the same head in the merge request (E6).

## Capabilities
### New Capabilities
- `solo-checks`: bounded execution of Solo's own offline suites.
### Modified Capabilities
- `pr-open`: verify approved commit IDs before pushing.
- `pr-merge`: verify the live base and require the approved head at merge.
- `commit-check`: add range freshness to per-commit checks.
- `workflow-guards`: add background verification and final evidence gates.

## Impact
Two PRs, about 870 changed lines excluding OpenSpec. The first changes the verifier and runs the offline suites in pairs in hooks and CI. The second updates the workflow instructions, installer checks and publication helpers. Direct callers must supply both commit IDs for writes. The PR opener requires Git 2.41 or newer. No live installation (E2–E8).
