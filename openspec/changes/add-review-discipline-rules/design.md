# Design
## Context
E1 agents/reviewer.md:15 — "For every function/signature/config key changed: `rg` all callers/consumers. A fix applied to one caller and not its siblings is a finding." — callers are grepped, but the same bug class elsewhere is not listed on the finding.
E2 agents/reviewer.md:17 — "Try to break it: empty input, missing env var, container restart, concurrent run, wrong cwd, first run vs re-run." — where the parse-once, illegal-state and crash-rerun probes join.
E3 agents/reviewer.md:26,30-34 — "`path:line: CRIT|WARN|CUT: <problem>. <fix>.`" then "Checked: …" / "Unverified: …" — output has no `Also at:` and no place for unchecked suspicions.
E4 skills/investigate/SKILL.md:21-30 — "## 2. Root cause" … "## 3. Counter-check (mandatory)" … "Record as `V1..Vn`." — no rule for repeated failed fixes.
E5 skills/tdd/SKILL.md:14-20 — "## 1. Red — observed failure gate … Failure must be the assertion failing, not an import error or typo." / "## 2. Green Smallest change that passes." — no bug-fix, no-op, first-run or scope rule.
E6 skills/refactor/SKILL.md:24-27 — "## 3. One move at a time Each step: one mechanical transform → run the tests → next." — says nothing on a red step, a drive-by fix or spreading edits.
E7 skills/comments/SKILL.md:21 — "A bot reviewer often comes back after a push: run the loop again on the new unresolved threads only" — the loop has no round limit.
E8 tests/guards.test.sh:167-191 — `cm="$(cat "$P/skills/comments/SKILL.md" …)"` … `! rg -q 'rebase' <<<"$s4"` … `! rg -qF 'git push' <<<"$cm"` — comments text must not gain `rebase` in step 4 or `git push` anywhere; new guard cases go beside these.
E9 tests/guards.test.sh:43-47,67 — investigate must keep `read-issue\.sh`, `outsider`, `claim`; reviewer must keep `REVIEW\.md`.
E10 NOTICE:4-31 — humanizer, Han and oh-my-claudecode entries (Han's from fix-notice-and-small-fixes, this branch's base), then the three copyright lines above one MIT permission text; skills/investigate/SKILL.md:9-10 already carries a Han header for its counter-check.
E11 ub-mode `SKILL.md`:43 — "When two fixes that share one premise fail the same gate, write that premise in one sentence" — premise rule source.
E12 ub-mode `SKILL.md`:65,77-78,81-83 — "makes the illegal states impossible", "Parse outside data once, where it comes in.", "Running it twice, or running it after a crash halfway through, ends in the same state." — reviewer probe sources.
E13 ub-mode `SKILL.md`:106 — "If the test would still pass when every function returned nothing, throw it out." — no-op test source; ub-mode LICENSE: "Copyright (c) 2026 Robert C. Martin", MIT.
E14 Han `han-coding/skills/tdd/references/failure-modes.md`:113,128,139 — "## 9. Asserting the bug instead of the fix", "## 10. Making a test pass by changing code the ticket does not own", "The scope gate." — bug-fix and scope rule sources.
E15 Han `han-coding/skills/tdd/SKILL.md`:41 — "A test that passes on first run is a stop-and-diagnose signal" — first-run rule source.
E16 Han `han-coding/skills/refactor/SKILL.md`:50-58 — "A red suite after a step means revert the step, not patch forward." … "stop, report the spread, and let the user re-scope" … "no drive-by bug fixes" — refactor rule sources; Han LICENSE: "Copyright 2026 Test Double, Inc.", MIT.
E17 claude.dev blog "How the Claude Code team does code review" (2026-10-15) — "A round cap. After three rounds, the reviewer asks the author to step back and reconsider the approach." and "Flag the class of bug, so the author fixes every instance, not one line." — public reasoning for the round cap and `Also at:`; about 59% of what later rounds flagged predated the first pass.

## Goals / Non-Goals
**Goals:**
- Each rule one or two lines, reworded, in the step it governs; skills stay in their 15-50 line range.
- Every derived rule credited in `NOTICE` and the file's header.
**Non-Goals:**
- A round counter script or forge query — reopen when a session restart loses count and a PR loops past three rounds.
- The round cap in `/solo:review` — reopen when execute or pr-ready re-runs review more than three times on one branch.
- The premise rule in execute or comments — reopen when a fix loop there repeats a premise.
- A severity or confidence scheme for open questions — the existing `Unverified:` line covers inputs not inspected.

## Decisions
- Probes join reviewer step 4 as one clause (E2, E12); the verify-before-report checks become a new step before Output, in own words; `Also at:` extends the finding line format and step 2 (E1, E3, E17); `Open questions:` joins the end block next to `Unverified:` (E3).
- Premise rule goes at the head of investigate §4 Fix plan, where a third fix would be planned (E4, E11).
- TDD: bug-fix and no-op rules in §1 Red, first-run rule in §1 after "Run it", scope gate in §2 Green (E5, E13-E15). Refactor: three rules in §3 (E6, E16).
- Round cap in comments step 6, counted as passes of steps 2-5 on this PR within the current session only; an earlier session's rounds do not count (E7, E17); the ask uses AskUserQuestion, and the step adds neither `rebase` nor `git push` (E8).
- Header lines in the writer's `> Derived from …` form after the frontmatter: ub-mode in `agents/reviewer.md` and `skills/tdd/SKILL.md`; Han in `skills/tdd/SKILL.md`, `skills/refactor/SKILL.md`; the existing Han header of `skills/investigate/SKILL.md` gains the ub-mode premise rule instead of a second header. The reviewer's verify step, `Also at:` and the round cap are not derived text, so they get no header. `NOTICE` adds a ub-mode entry and extends the existing Han entry with the tdd and refactor rules, and the ub-mode copyright line joins the list above the shared MIT text (E10). Stacked on fix-notice-and-small-fixes, so each entry and header is written once.
- Guard cases in `tests/guards.test.sh` named after each scenario, asserting the key phrase in the right step (E8, E9).

## Risks / Trade-offs
- The round count lives in the session; a new session starts at zero (Non-Goal above).
- Text checks prove the rule is written, not that an agent follows it; `evals/` covers triggering only.
- Stacked on fix-notice-and-small-fixes: a rewrite of that branch means rebasing this one onto it.

## Open Questions
None. Answered at approval: this branch stacks on fix-notice-and-small-fixes; the round cap counts rounds within one session only.
