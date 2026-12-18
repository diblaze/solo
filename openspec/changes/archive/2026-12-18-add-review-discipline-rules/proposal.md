# Proposal

Status: done
Issue: diblaze/solo#44

## Why
The reviewer reports single lines, so a bug class is fixed one round at a time, and it can report suspicions it never checked against guards, the framework or a failing input. Investigate, tdd and refactor lack the stop rules that catch the common ways an agent fakes progress: a third fix on an untested premise, a bug-fix test that asserts the bug, green bought by editing code the change does not own, a patch forward over a red refactor step. Review threads can loop without end.

## What Changes
- The reviewer probes three more failure classes: outside data parsed or re-checked past its entry point, a runtime check guarding a state the types could rule out, an operation that ends differently when run twice or rerun after a crash.
- Every reviewer finding carries an `Also at:` list of the same bug class elsewhere, from a grep.
- The reviewer reports only findings it checked: a behavioral claim needs no guard outside the hunk, no framework handling and a concrete failing input; a CUT or a coverage finding needs concrete proof of redundancy or omission. The rest become open questions.
- Investigate tests the shared premise, in one sentence, after two fixes resting on it failed the same check.
- TDD: a bug-fix test asserts the correct behavior; green may not come from code the change does not own; a test that would pass against a no-op implementation is thrown out; a test that passes on its first run stops the loop for a diagnosis.
- Refactor: red after a move means revert, never patch forward; no drive-by fixes; edits spreading past the target stop for a re-scope.
- Comments counts the fix rounds right after fetching, before triage, and after the third on a pull request in one session asks the user to reconsider the approach.
- `NOTICE` credits ub-mode and extends the Han entry with the derived rules; each derived file carries a header line.

## Capabilities
### New Capabilities
- `review-discipline`: what the reviewer agent probes, how a finding names its bug class elsewhere, and what it must check before reporting
- `build-discipline`: the stop rules of investigate, tdd and refactor
### Modified Capabilities
- `review-threads`: adds a requirement capping fix rounds

## Impact
`agents/reviewer.md`, `skills/investigate/SKILL.md`, `skills/tdd/SKILL.md`, `skills/refactor/SKILL.md`, `skills/comments/SKILL.md`, `NOTICE`, `tests/guards.test.sh`. No script, dependency or config key. Estimate about 110 changed lines, one PR.
