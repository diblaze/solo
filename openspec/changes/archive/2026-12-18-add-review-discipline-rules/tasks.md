# Tasks
## 1. Reviewer discipline
- [x] 1.1 Failing cases in `tests/guards.test.sh` (E9) proving "Rerun probe in the procedure" (reviewer step 4 names parsing once, illegal states and a crash halfway), "Same bug elsewhere listed" (step 2 and the finding format carry `Also at:`), "Unchecked suspicion becomes an open question" (a step before Output names the guard outside the hunk, the framework, a concrete failing input, and the end block has `Open questions:`); verify: `bash tests/guards.test.sh` fails on the first new case
- [x] 1.2 `agents/reviewer.md` steps 2 and 4, a new verify step, the finding format and end block (E1-E3, E12, E17); ub-mode header line; verify: the 1.1 cases pass

## 2. Build discipline
- [x] 2.1 Failing cases in `tests/guards.test.sh` proving "Third fix on an untested premise refused" (investigate §4), "Bug-fix test asserts the fix" and "No-op test thrown out" and "First-run pass diagnosed" (tdd §1), "Out-of-scope green refused" (tdd §2), "Red move reverted" and "Spreading edits stop the refactor" (refactor §3, with `patch forward` and `drive-by`); the existing investigate case still passes (E9); verify: `bash tests/guards.test.sh` fails on the first new case
- [x] 2.2 `skills/investigate/SKILL.md` §4 premise rule (E4, E11), ub-mode credit added to the existing Han header (E10); verify: the investigate cases pass
- [x] 2.3 `skills/tdd/SKILL.md` §1 and §2 rules (E5, E13-E15), Han and ub-mode header; verify: the tdd cases pass
- [x] 2.4 `skills/refactor/SKILL.md` §3 rules (E6, E16), Han header; verify: the refactor cases pass and `wc -l skills/{investigate,tdd,refactor}/SKILL.md agents/reviewer.md` shows none over 50

## 3. Round cap
- [x] 3.1 Failing case in `tests/guards.test.sh` proving "Fourth round asks first" (comments step 6 names three rounds, `AskUserQuestion` and reconsidering the approach; step 4 still has no `rebase`, the file no `git push`) (E8); verify: it fails
- [x] 3.2 `skills/comments/SKILL.md` step 6 round cap (E7, E17); verify: `bash tests/guards.test.sh` passes

## 4. Credit
- [x] 4.1 `NOTICE`: ub-mode entry (URL, MIT; reworded rules in `agents/reviewer.md`, `skills/investigate/SKILL.md`, `skills/tdd/SKILL.md`), the existing Han entry extended with the reworded rules in `skills/tdd/SKILL.md` and `skills/refactor/SKILL.md`, and the ub-mode LICENSE's copyright line added to the copyright lines above the one MIT text (E10, E13, E16); verify: `rg -c '^Copyright' NOTICE` prints 5 and `rg -c 'skills/refactor/SKILL.md' NOTICE` prints 1 or more

## 5. Review fixes
- [x] 5.1 Case "Cut and coverage findings need proof, not a failing input" in `tests/guards.test.sh`, watch it fail, then scope reviewer step 8 to behavioral claims (E18); verify: the harness passes
- [x] 5.2 "Fourth round asks first" moved to comments step 1 (count before triage, every invocation), and "Out-of-scope green refused" names code outside the approved scope; watch both fail, then fix `skills/comments/SKILL.md` and `skills/tdd/SKILL.md` (E19, E20); verify: the harness passes
- [x] 5.3 "Third fix on an untested premise refused" requires writing then testing the premise, and "Bug-fix test asserts the fix" requires the rewrite clause and a red that counts the bug's exception; watch both fail, then reword tdd §1 (E5); verify: the harness passes and mutants dropping either clause fail it

## 6. Check
- [x] 6.1 `lefthook run pre-push --all-files`
