# Tasks

Script tests live in `skills/review/scripts/editors.test.sh`: throwaway repos and a stub `opencode` on `PATH` that serves session and paged message JSON and logs its calls. Text tests live in `tests/guards.test.sh`. Each test is a `case=` with the scenario's name.

## 1. Record which models edited
- [x] 1.1 Failing tests in `editors.test.sh` for attribution: "Delegated edits recorded", "Inline edits recorded", "Fallback edits recorded for both", "Model switched between edit turns" (the stub's selected model differs from its edit turns; an edit sits on page two)
- [x] 1.2 Failing tests in `editors.test.sh` for gaps: "Earlier edits unknown on resume", "Session evidence unavailable", "Evidence survives commit and resume" (with an autosquash), "Plan files not counted", "Bad evidence input refused"
- [x] 1.3 Failing guard cases: "Editing skills record their edits" (all eight skills; in execute the order settle, own test, child, inline fallback), "Claude Code records nothing" (every record step is scoped to OpenCode)
- [x] 1.4 Add `record` to `skills/review/scripts/editors.sh` (E6, E8, E10), covering deleted files, symlinks and paths with spaces; verify: `bash skills/review/scripts/editors.test.sh`
- [x] 1.5 Add the record steps to `skills/{execute,slop,review,pr-ready,comments,tdd,refactor,map}/SKILL.md` (E3, E4); in execute also after a resume and for each returned child, blocked ones included; verify: `bash tests/guards.test.sh`
- [x] 1.6 Register the test in `lefthook.yml` (both hooks), `.github/workflows/ci.yml`, `AGENTS.md` and the README test list; add the script's README row; verify: `rg -l editors.test.sh lefthook.yml .github/workflows/ci.yml AGENTS.md README.md` lists all four

## 2. Route and verify the review by its editors
- [ ] 2.1 Failing `route` tests in `editors.test.sh`, run against agent files written by `opencode/install.sh`: "GPT edits get a Claude reviewer", "Claude edits get a GPT reviewer" (with `--hard`), "Aliased editor model classified", "Mixed editors disclosed", "Unknown editor asks first", "Other-family reviewer unavailable", "No distinct fallback", "Family read from the agent description"
- [ ] 2.2 Failing `verify` tests in `editors.test.sh`: "Independent review verified", "Reviewer ran on another model than its agent names", "Failed or empty review not counted", "Unverifiable reviewer not counted as independent", "Fallback reports its family"
- [ ] 2.3 Replace the session-based guard cases (E12) with "Named reviewer not swapped", "Claude Code keeps its reviewer" and "Unapproved overlap stops the gate" (execute, pr-ready and ship stop on `not independent` without `(approved)`; review asks before it dispatches)
- [ ] 2.4 Add `route` and `verify` to `skills/review/scripts/editors.sh` (E6, E7, E10, E11); verify: `bash skills/review/scripts/editors.test.sh`
- [ ] 2.5 Rewrite steps 3, 4 and 6 of `skills/review/SKILL.md` to call them, keeping the named reviewer, the 400-line effort rule and the Claude Code path, and taking the session's family for step 4 from `verify`; add the stop to `skills/execute/SKILL.md`, `skills/pr-ready/SKILL.md` and `skills/ship/SKILL.md` (E1, E5); verify: `bash tests/guards.test.sh`
- [ ] 2.6 Update the README OpenCode section (editors decide, when it asks, evidence is local, aliases need a family line) and the review row of `skills/AGENTS.md`; verify: `rg -n 'other model family than your session' README.md` finds nothing

## 3. Check
- [ ] 3.1 `lefthook run pre-push --all-files`
- [ ] 3.2 Smoke test with an isolated installation and existing logins: a Claude session with a GPT implementer gets Claude (default or family copy), and a GPT session with a Claude implementer gets GPT; both end in a `verify` that reports independent
