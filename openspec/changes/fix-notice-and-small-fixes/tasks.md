# Tasks
## 1. Upstream credit
- [x] 1.1 `NOTICE`: after the humanizer entry add a Han entry (URL, "Copyright 2026 Test Double, Inc.", MIT; derived and reworded: the Evidence and YAGNI sections of `skills/brainstorm/SKILL.md`, the counter-check of `skills/investigate/SKILL.md`) and an oh-my-claudecode entry (URL, "Copyright (c) 2025 Yeachan Heo", MIT; derived: smell classes, pass order and UI-defaults list of `skills/slop/SKILL.md` from its `ai-slop-cleaner`); put all three copyright lines above the one MIT permission text (E1, E3-E7); verify: `rg -c 'Test Double|Yeachan Heo|Siqi Chen' NOTICE` prints 3 or more
- [x] 1.2 Header line after the frontmatter, writer form (E2), in `skills/brainstorm/SKILL.md` and `skills/investigate/SKILL.md` (Han) and `skills/slop/SKILL.md` (oh-my-claudecode); verify: ``rg -l 'See `NOTICE` at the repo root' skills | wc -l`` prints 5 and `bash tests/guards.test.sh` passes

## 2. Plan gate
- [ ] 2.1 Failing cases in `tests/guards.test.sh` (E12): "Summary shown in the approval dialog" (plan step 5 and ship step 3 name `AskUserQuestion`, `preview`, a fenced block for the path; the PR-split phrase at line 197 kept), "Windows path shown under WSL" (plan step 5 names `WSL_DISTRO_NAME` and `\\wsl$`), "Preview rejected" (plan step 5 says the summary goes to chat and the path into the approve option's `description`), "Opus session plans inline" (plan step 3 names inline planning on Opus to `agents/planner.md` and no longer says `Do not plan inline`), "Small change planned inline" (step 3 has `three files or fewer`), "Fable or big surface dispatched" (step 3 dispatches `solo:planner` for `model: "fable"` and for a surface that needs `solo:explorer`); verify: `bash tests/guards.test.sh` fails on the first new case
- [ ] 2.2 `skills/plan/SKILL.md` steps 3 and 4 (E8, E9): inline vs dispatch rule, unknown model counts below Opus, inline plan follows `agents/planner.md`, runs the same validate command and fixes its own defects; verify: the step 3 cases pass
- [ ] 2.3 `skills/plan/SKILL.md` step 5 and `skills/ship/SKILL.md` steps 2-3 (E10, E11): one-line question, summary in the approve option's `preview`, absolute path and the WSL path each in a fenced block, rejected-preview fallback; ship points at plan step 5 for the format; verify: `bash tests/guards.test.sh` passes

## 3. Placeholder scan on added lines
- [ ] 3.1 New `skills/execute/scripts/placeholders.test.sh` (throwaway repo in `mktemp -d`, `unset GIT_DIR …`, fixtures from split strings) proving "Old placeholder in a touched file ignored", "Added placeholder reported", "Uncommitted and untracked work scanned", "Planning folder not scanned", "Unknown base refused", "Bare skip reported", "Conditional skip passes"; verify: `bash skills/execute/scripts/placeholders.test.sh` fails (no script)
- [ ] 3.2 New `skills/execute/scripts/placeholders.sh <base>` per design Decisions (E13, E16); verify: `bash skills/execute/scripts/placeholders.test.sh` and `shellcheck -S warning skills/execute/scripts/placeholders.sh` pass
- [ ] 3.3 `skills/execute/SKILL.md` step 8 runs `${CLAUDE_SKILL_DIR}/scripts/placeholders.sh <base>` (any line it prints blocks; conditional skips pass) without naming the markers literally, and `allowed-tools` gains `Bash(${CLAUDE_SKILL_DIR}/scripts/placeholders.sh *)` (E14); `tests/guards.test.sh` `READONLY[execute]` gains the same entry (E15), keeping "Read-only script runs without a prompt" and "State-changing script still asks" green
- [ ] 3.4 Add the harness to the test lists in `AGENTS.md`, `README.md`, `lefthook.yml` (both jobs) and `.github/workflows/ci.yml` (E25); verify: `bash tests/guards.test.sh` passes and `rg -c 'placeholders.test.sh' AGENTS.md README.md lefthook.yml .github/workflows/ci.yml` shows each file

## 4. Old shell named in review-md.sh
- [ ] 4.1 Case in `skills/review/scripts/review-md.test.sh` (E18) proving "Shell without the array builtins refused": `bash -c 'enable -n mapfile; . "$0"' "$RULES"` in a repo with a root `REVIEW.md` exits 127, stderr has `4.4`, stdout empty; verify: the harness fails on it
- [ ] 4.2 Feature probe after `set -euo pipefail` in `skills/review/scripts/review-md.sh` (E17), usage comment names the exit; verify: `bash skills/review/scripts/review-md.test.sh` and shellcheck pass
- [ ] 4.3 Cases proving "Change script on an old shell refused" in `skills/plan/scripts/scripts.test.sh` (each change script run as `bash -c 'enable -n mapfile; . "$0" "$@"' <script> <args>` exits 127, stderr has `4.4`) and "Commit guard on an old shell" in `skills/execute/scripts/commit-guard.test.sh` (same run on a commit event exits 127, stderr has `4.4`); watch both fail, then the same probe in `skills/plan/scripts/common.sh` after the `rg` check and in `skills/execute/scripts/commit-guard.sh` after its `GIT_DIR` line (E16, E27); verify: both harnesses and shellcheck pass

## 5. Fence parsing in check-map.sh
- [ ] 5.1 Cases in `skills/map/scripts/check-map.test.sh` proving "Tilde fence skipped", "Longer fence holds a shorter one", "Link after a closed fence checked"; verify: the harness fails on the first two
- [ ] 5.2 `unfenced <file>` bash loop replacing the awk at `skills/map/scripts/check-map.sh:20` (E19); the existing three-backtick case still passes (E20); verify: `bash skills/map/scripts/check-map.test.sh` and shellcheck pass

## 6. Fixups and markers refused at PR open
- [ ] 6.1 Cases in `skills/pr-ready/scripts/open-pr.test.sh` (E23) proving "Fixup commit refused", "Ponytail marker refused" (both also with `--dry-run`: no write in the gh log, branch not on the remote) and "Marker mentioned in prose opens"; marker fixtures built from split strings; verify: the harness fails on the first new case
- [ ] 6.2 Both refusals in `skills/pr-ready/scripts/open-pr.sh` between `subjects` and `ensure_label` (E22, E24), usage comment updated; verify: `bash skills/pr-ready/scripts/open-pr.test.sh` and shellcheck pass
- [ ] 6.3 Docs: open-pr rows in `README.md` and `skills/pr-ready/scripts/AGENTS.md`, check-map and review-md rows in `README.md`, and pr-ready sections 2 and 3 note that open-pr.sh enforces the marker and fixup rules (E21, E26); verify: `rg -n 'fixup' README.md skills/pr-ready/scripts/AGENTS.md` shows the rows

## 7. Check
- [ ] 7.1 `lefthook run pre-push --all-files`
