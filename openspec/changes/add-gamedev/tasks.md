# Tasks

Text cases go in `tests/guards.test.sh`, one `case=` per scenario name, against the section that holds the rule.

## 1. LFS in the shared handoff
- [x] 1.1 Precondition, before any edit outside this change folder: the command below exits 0, and each of P1 to P7 has its actual `path:line` on the parent added in `design.md`. The command fails → stop and report; no stash, no reset. An item means something else than planned → stop and ask (design.md, Decisions).
  ```bash
  set -euo pipefail
  tip="$(rg -o -r '$1' '^- Parent tip: `([0-9a-f]{40})`$' openspec/changes/add-gamedev/design.md)"
  git fetch origin +refs/heads/feat/appdev:refs/remotes/origin/feat/appdev
  [ "$(git rev-parse origin/feat/appdev)" = "$tip" ]
  [ "$(git rev-parse refs/heads/feat/appdev)" = "$tip" ]
  [ "$(git merge-base HEAD origin/feat/appdev)" = "$tip" ]
  [ "$(gh pr view feat/appdev --json state,headRefOid --jq '.state + " " + .headRefOid')" = "OPEN $tip" ]
  [ -n "$(git ls-tree -r --name-only "$tip" -- openspec/changes/archive | rg -- '-add-appdev/proposal\.md$')" ]
  [ -z "$(git ls-tree -r --name-only "$tip" -- openspec/changes/add-appdev)" ]
  git ls-files --error-unmatch skills/plan/scripts/handoff-state.sh skills/plan/scripts/handoff-state.test.sh skills/plan/references/handoff.md skills/appdev/SKILL.md evals/appdev/prompt.md
  rg -q 'Turn covers only its named groups' openspec/specs/machine-handoff/spec.md
  bash skills/plan/scripts/handoff-state.test.sh
  ```
- [x] 1.2 Cases in `skills/plan/scripts/handoff-state.test.sh` with a `git-lfs` stub prove "Missing LFS content refused" (no tool, pointer; both forms) and "Repository without LFS needs no LFS tool"; a text case on `skills/plan/references/handoff.md` proves "Receiver without LFS content stops" (P1, P2). Verify: they fail.
- [x] 1.3 LFS check and `lfs:` line in `skills/plan/scripts/handoff-state.sh`, the LFS rule in `handoff.md`, the script's README row (P1, P2, E8, E9). Verify: 1.2 passes, and `bash opencode/install.test.sh`.

- [x] 1.4 Review "Missing LFS content refused" and "Receiver without LFS content stops": exempt empty files and symlinks, and distinguish local setup from missing remote objects. Run handoff and guard tests.

- [x] 1.5 For "Receiver without LFS content stops", check symlinks by index mode, allow removal of the final asset and route local failures locally in both skills. Verify the handoff and guard tests.

## 2. /solo:gamedev
- [ ] 2.1 Placement cases on `skills/gamedev/SKILL.md` prove "Unapproved game change goes to planning", "Suitable game task stays on the server", "Hard need decides first", "Workstation tasks share one handoff", "Acceptance checks assigned to roles", "Heavy game task checks capacity", "Light game task skips the check", "Busy server keeps its services", "Capacity cannot be read" (E1, P4, P5). Verify: they fail.
- [ ] 2.2 Evidence and licence cases prove "Engine version mismatch stops the workstation", "Game evidence complete", "View not captured", "Appearance approved by the user", "Later change makes approval stale", "Rejected view is corrected", "Optional Apple check deferred", "Required Apple check blocks completion", "No engine skill installed", "Installed skill checked before use", "Asset without a known licence held back", "Engine licence missing" (E2, E3, E7, P2). Verify: they fail.
- [ ] 2.3 `evals/gamedev/` (`prompt.md`, `fires.md`, `not-plan.md`, `not-execute.md`, `not-pr-ready.md`, `not-appdev.md`), `not-gamedev.md` in `evals/plan`, `evals/execute`, `evals/pr-ready` and `evals/appdev`, boundary pairs `gamedev plan`, `gamedev execute`, `gamedev pr-ready`, `appdev gamedev` and chaining pairs `plan gamedev`, `execute gamedev`, `pr-ready gamedev` prove "Game handoff request goes to gamedev" (E5, P6). The prompt names an approved game change and asks for the text to paste on the GPU workstation.
- [ ] 2.4 `skills/gamedev/SKILL.md`: placement and capacity, plan inputs, what it adds to each shared template, appearance, platforms, engine skills, licences; calls `${CLAUDE_SKILL_DIR}/../plan/scripts/handoff-state.sh`, reads `${CLAUDE_SKILL_DIR}/../plan/references/handoff.md`, runs execute with named groups, restates none of their rules; no `allowed-tools`. Name each skill in the other's description, in `skills/appdev/SKILL.md` too (E1, E2, E3, E4, E7, P2 to P6). Verify: `bash tests/guards.test.sh && bash opencode/install.test.sh` (E6).
- [ ] 2.5 Register the skill in every file of E8, raising each count by one skill over what `add-appdev` left (planned: 20 → 21 skills, 15 → 16 helpers, 60 → 63 runs); leave `version` alone. Verify: `claude plugin validate --strict . && bash skills/map/scripts/check-map.sh`.

- [ ] 2.6 Verify "Later change makes approval stale" from a nested directory and guard the root pathspec.

## 3. Check
- [ ] 3.1 `lefthook run pre-push --all-files` (E10)
