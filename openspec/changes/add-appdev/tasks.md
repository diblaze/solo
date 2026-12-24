# Tasks

Text cases go in `tests/guards.test.sh`, one `case=` per scenario name, matched against the section that holds the rule. Script cases go in `skills/plan/scripts/handoff-state.test.sh` (throwaway repo, local bare origin; E13).

## 1. Shared machine handoff
- [x] 1.8 Extend "First visit to a branch" to a local branch without a worktree. Verify guards and installation.
- [x] 1.7 Review fixes for "First visit to a branch", "Another machine must act" and "Other machine's groups left open": guard first use, refused returns, append-only handoffs and machine ownership. Verify handoff, guards and install tests.
- [x] 1.0 Cover "Another machine must act" in the shared reference and guards, including the receiving session's return instructions. Verify: `bash tests/guards.test.sh` (E8).
- [x] 1.1 Precondition: `git ls-files skills/gamedev '*handoff*'` on the base prints nothing (E14). It prints paths → the landing order was broken: stop and revise this change first.
- [x] 1.2 `skills/plan/scripts/handoff-state.test.sh` proves "Clean pushed commit handed out", "Dirty tree refused", "Unpushed commit refused", "Unreachable remote refused", "Unfit branch refused", "Returned commit accepted", "Check-only return accepted", "Stale or unrelated return refused", "Malformed commit refused". Verify: it fails.
- [x] 1.3 `skills/plan/scripts/handoff-state.sh`, both forms (E6). Verify: 1.2 passes.
- [x] 1.4 `tests/guards.test.sh` cases on `skills/plan/references/handoff.md` prove "Sender stops writing while work is out", "Receiver checkout differs from the prompt", "Shared checkout refused", "Outbound prompt complete", "Private details left out", "Return prompt complete", "Failed return becomes a correction prompt", "Changed requirement goes back to planning", "Missing tool reported", "Handoff push asks first", "Push yes does not cover the merge", "Reported models shown as a claim"; a case on `skills/execute/SKILL.md` step 2 proves "Other machine's groups left open". `opencode/install.test.sh` proves "Prompt pasted into the other host": no `/solo:` or `@solo-` in the source or installed `handoff.md` (E8). Verify: both fail.
- [x] 1.5 `skills/plan/references/handoff.md`: rules, then Outbound, Return and Correction templates, with no app wording (E4, E5, E8). Add the named-groups sentence to `skills/execute/SKILL.md` step 2 (E2). Verify: `bash tests/guards.test.sh && bash opencode/install.test.sh`.
- [x] 1.6 Register the script and its test in `lefthook.yml`, `.github/workflows/ci.yml`, `AGENTS.md`, `README.md` and `skills/plan/scripts/AGENTS.md` (E12). Verify: `bash skills/map/scripts/check-map.sh && lefthook run pre-push --all-files`.

## 2. /solo:appdev
- [x] 2.7 Cover "Optional target deferred" with plain deferred notes and "UI evidence complete" through PR preparation and comment fixes. Verify guards and installation (E3, E5).
- [x] 2.6 For "UI evidence complete", reopen stale target checks after fixes. Limit the trigger eval to the first turn (E10). Verify guards.
- [x] 2.1 `tests/guards.test.sh` placement cases on `skills/appdev/SKILL.md` prove "Unapproved app change goes to planning", "Ordinary app work stays on Linux", "Running UI goes to Windows", "Backend on Windows only on request", "Workstation checks batched", "Heavy task checked against free capacity", "Light task not measured", "Capacity check changes nothing", "Busy server not overloaded", "No Mac configured", "Ready Mac gets Apple work only". Verify: they fail.
- [x] 2.2 `tests/guards.test.sh` evidence cases prove "Optional target deferred", "Required target blocks completion", "Stand-in does not count", "UI handoff without a contract refused", "Contract mismatch returned", "App without a backend", "Fixture with real data refused", "UI evidence complete", "Capture missing", "Repository without recorded commands". Verify: they fail.
- [x] 2.3 `evals/appdev/` (`prompt.md`, `fires.md`, `not-plan.md`, `not-execute.md`, `not-pr-ready.md`), `not-appdev.md` in `evals/plan`, `evals/execute` and `evals/pr-ready`, boundary pairs `appdev plan`, `appdev execute`, `appdev pr-ready` and chaining pairs `plan appdev`, `execute appdev`, `pr-ready appdev` in `tests/guards.test.sh` prove "App handoff request goes to appdev" (E10, E13). The prompt names an approved mobile app change and asks to split it between the Linux server and the Windows workstation.
- [x] 2.4 `skills/appdev/SKILL.md`: placement, capacity, targets, contract and fixtures, evidence; calls `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh` and reads `${CLAUDE_SKILL_DIR}/../plan/references/handoff.md`; no `allowed-tools`; the description says web, mobile and desktop apps, not games, and names no skill that does not exist (E1, E3, E9, E11). Verify: `bash tests/guards.test.sh && bash opencode/install.test.sh`.
- [x] 2.5 Register the skill in `README.md`, `skills/AGENTS.md`, `evals/run.sh`, `plugin.json` and `marketplace.json`, raising each count by one skill (19 → 20 skills, 14 → 15 helpers, 57 → 60 runs); leave `version` alone (E12). Verify: `claude plugin validate --strict . && bash skills/map/scripts/check-map.sh`.

## 3. Check
- [x] 3.1 `lefthook run pre-push --all-files` (E15)
