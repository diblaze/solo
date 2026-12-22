# Tasks

All tests are offline: temp config directories, the stub `opencode` (E16), no model calls. Each test is a `case=` with the scenario's name.

## 1. Install an agent per route
- [x] 1.1 Failing tests in `opencode/install.test.sh`: "Agent built for a route" (also a read-only role, `#default`, an aliased family), "Route reuses a matching agent", "Malformed route refused", "Route name collision refused", "Install without routes unchanged" (compares the agent list and removes a route)
- [x] 1.2 Parse, validate and build `route` lines in `opencode/install.sh`, with the any-tier family lookup for routed models (E1, E3, E4, E5); verify: `bash opencode/install.test.sh`
- [x] 1.3 Document the line format, contexts, `ask` and the agent names in `README.md`'s OpenCode section with placeholder providers; verify: `rg -n '^route ' README.md` shows the example

## 2. Pick an agent
- [x] 2.1 Failing tests in `skills/plan/scripts/routes.test.sh`, against a config written by `opencode/install.sh`: "First preference picked", "Preference without an agent skipped", "Malformed preference refused at pick", "Label preferred over level", "No route keeps the usual agent", "Pick carries its reason"
- [x] 2.2 Failing tests there for consent and overrides: "Fable preference asks first", "Marked preference asks first", "Declined preference skipped", "Override by family", "Override by model or agent", "Override without a match"
- [x] 2.3 Failing tests there for errors and escalation: "Next preference after a provider error", "Every preference unavailable", "Failed check moves up a level", "Second failed check stops routing"; plus an unavailable escalation target, and `--use` with `--skip` refused
- [x] 2.4 Add `skills/plan/scripts/routes.sh` with `list` and `pick` (E1, E2, E8); verify: `bash skills/plan/scripts/routes.test.sh`
- [x] 2.5 Register the test in `lefthook.yml` (both hooks), `.github/workflows/ci.yml`, `AGENTS.md` and `README.md`; add the script to `README.md`'s script table and `skills/plan/scripts/AGENTS.md`; verify: `rg -l 'routes\.test\.sh' lefthook.yml .github/workflows/ci.yml AGENTS.md README.md skills/plan/scripts/AGENTS.md` lists all five

## 3. Route explorers, planners and task groups
- [ ] 3.1 Failing guard cases in `tests/guards.test.sh`: "Dispatching skills route" (every skill in E14 calls `routes.sh pick` or uses execute step 4), "Claude Code does not route" (each such line is OpenCode only), "Planner preference dispatched", "Blocker not escalated", "Actual model reported"
- [ ] 3.2 Keep the existing guard cases green: "Role runs at its tier", "Behavior fix raises the implementer", "Heavy group on the large tier", "New code at the default tier", "Fable approved but not installed", "Opus session plans inline", "Small change planned inline", "Fable or big surface dispatched"
- [ ] 3.3 Rewrite `skills/execute/SKILL.md` step 4: levels and label, pick, printed reason, ask, override, and separate handling of a provider error, a failed check and a blocker, with a record after every child; add picked and actual models to the step 11 report (E7, E8, E9, E10); verify: `bash tests/guards.test.sh`
- [ ] 3.4 Add planner and explorer picks to `skills/plan/SKILL.md` steps 2 and 3 (E8), and one OpenCode-only pick line to `skills/{standard,brainstorm,docs,investigate,gap-analysis,map}/SKILL.md` (E14, E15); verify: `bash tests/guards.test.sh && bash opencode/install.test.sh`

## 4. Route reviewers within the independent family
- [ ] 4.1 Failing tests in `skills/review/scripts/editors.test.sh`: "Reviewer preference of the independent family" (normal and `--hard`), "Guarded reviewer asks first", "Failed reviewer preferences tried in order"
- [ ] 4.2 Keep its existing cases green without routes: "Other-family reviewer unavailable", "No distinct fallback", "Fallback reports its family", "Family read from the agent description"
- [ ] 4.3 Read reviewer routes in `skills/review/scripts/editors.sh route`, accept repeated `--failed`, add `consent` (E6, E11, E12); verify: `bash skills/review/scripts/editors.test.sh`
- [ ] 4.4 Update `skills/review/SKILL.md` step 3 for repeated `--failed` and `consent`, keeping the named reviewer (E13), and `README.md`'s review paragraphs, with the note that mixed-family groups lead to the approval question; verify: `bash tests/guards.test.sh`

## 5. Check
- [ ] 5.1 `lefthook run pre-push --all-files`
