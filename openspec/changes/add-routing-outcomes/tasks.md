# Tasks
## 1. Implementer attempts are recorded
- [x] 1.1 Failing tests in `skills/plan/scripts/outcomes.test.sh` (throwaway repo, temp `HOME`/`XDG_*`, stub `opencode` on `PATH`, no network), one case each: "Attempt recorded", "Retry and escalation marked", "Unreadable session kept as unknown", "No content stored", "Stored outside the repository", "Invalid input not recorded", "Recording turned off"
- [x] 1.2 `skills/plan/scripts/outcomes.sh` with `add` (E7, E8, E9); verify: the cases above pass, `shellcheck -S warning`
- [x] 1.3 Failing guard `tests/guards.test.sh` case "Claude Code records no outcome": every `outcomes.sh` line in a skill starts "OpenCode only", and execute names `add` with `--after`
- [x] 1.4 One OpenCode-only line in `skills/execute/SKILL.md` step 4: after each attempt's result is known, `outcomes.sh add` (provider error → `error`, blocker → `blocked`) (E2, E3, E11); add the test to `lefthook.yml`, `.github/workflows/ci.yml`, root `AGENTS.md`, and the script to `skills/plan/scripts/AGENTS.md`; verify: `bash tests/guards.test.sh`

## 2. Completed reviews are recorded
- [ ] 2.1 Set `XDG_STATE_HOME` to the temp dir in `skills/review/scripts/editors.test.sh`, then failing cases there: "Completed review recorded", "Mixed editors not attributed", "Failed review not recorded", "Recording failure does not block" (E10)
- [ ] 2.2 `review` in `outcomes.sh`; `verify` in `skills/review/scripts/editors.sh` counts severity lines and calls it (E4, E5, E6); update the "Neither writes evidence" sentence in `README.md` (E13); verify: `bash skills/review/scripts/editors.test.sh` and `bash opencode/install.test.sh`

## 3. Counts can be read and cleared
- [ ] 3.1 Failing cases in `skills/plan/scripts/outcomes.test.sh`: "Counts shown" (also a repeated ID counted once), "No records", "Damaged record skipped", "Records cleared"
- [ ] 3.2 `stats` and `clear` in `outcomes.sh` (E9, E12); verify: the cases above pass
- [ ] 3.3 README: script table row, test list, and a short note on what is stored, where, `outcomes off`, `clear` and the installed script path (E12)

## 4. Check
- [ ] 4.1 `lefthook run pre-push --all-files` (E14)
