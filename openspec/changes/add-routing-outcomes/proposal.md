# Proposal

Status: approved
Issue: diblaze/solo#59

## Why
Route preferences in OpenCode are set by guesswork: nothing keeps which model passed, failed or needed a second attempt. A passive local record gives that evidence before any recommendation logic is worth building.

## What Changes
- In OpenCode, each delegated implementer attempt is recorded locally: level, label, selected and actual model and variant, result, whether it was a retry or escalation, elapsed time
- In OpenCode, each completed, verified review records the reviewer's model, elapsed time, reported CRIT/WARN/CUT counts and which single model edited, or "mixed"/"unknown"
- A script shows counts on demand, clears the records, and recording can be turned off in the models file
- No change to routes, picks, gates or Claude Code; no model calls, background jobs or uploads

## Capabilities
### New Capabilities
- `routing-outcomes`: local record of routed work and its on-demand counts

### Modified Capabilities
None.

## Impact
New `skills/plan/scripts/outcomes.sh` and its test; `skills/review/scripts/editors.sh` (`verify`) and its test; one OpenCode-only line in `skills/execute/SKILL.md`; `tests/guards.test.sh`, `lefthook.yml`, CI, README, AGENTS.md files. New config line `outcomes off` in `solo-models`. New data file under the user's state directory. No new dependency. Estimate: ~350 changed lines, one PR.
