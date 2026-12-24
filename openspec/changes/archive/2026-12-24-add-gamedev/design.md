# Design
## Context
On `main` (`efe5c09`):
- E1 `skills/plan/SKILL.md:22` — "then sets `Status: approved` and `Issue: owner/repo#n`"; `skills/execute/SKILL.md:23` — "`Status: approved` in `proposal.md` required; otherwise stop" — approval travels in the change folder.
- E2 `skills/plan/scripts/set-status.sh:18-21` — "unticked tasks above; not done" — an open box already blocks `done`, so appearance and required platform checks need only a box.
- E3 `skills/pr-ready/SKILL.md:50,55` — separate questions for push and merge; `:34` folds `--fixup` commits.
- E4 `tests/guards.test.sh:384-398` — "allowed-tools is not exactly" — a skill without a `READONLY` entry pre-approves nothing.
- E5 `tests/guards.test.sh:446-490` — each skill needs `evals/<skill>/`; boundary pairs `:464`, chaining pairs `:473`, grader shape `:479`; `evals/brainstorm/` — file shapes.
- E6 `opencode/install.test.sh:36,60,83` — loops over every skill: installed, script paths resolve, no Claude-only names.
- E7 `skills/standard/SKILL.md:28-37` — `## Coding standard` holds stack, version and check command — engine, version, headless check, play and capture commands live there per game.
- E8 Registries: `README.md:7,32-52,97-118`, `skills/AGENTS.md:8-28`, `evals/run.sh:3`, `.claude-plugin/plugin.json:4`, `.claude-plugin/marketplace.json:9`.
- E9 git-lfs manual, `git lfs ls-files`: "An asterisk (*) after the OID indicates a full object, a minus (-) indicates an LFS pointer."
- E10 `AGENTS.md:4` — "Check: `lefthook run pre-push --all-files` — must be green before a PR"; `lefthook.yml:13-20` — the jobs it runs.

- Parent tip: `cd09896338b057e14c6b1574d36aef54e8923218`

Dependency checklist verified against PR #56. The design citations below refer to `openspec/changes/archive/2026-12-24-add-appdev/` on the parent.

| Item | Parent evidence |
|---|---|
| P1 | `skills/plan/scripts/handoff-state.sh:4-7` |
| P2 | `skills/plan/references/handoff.md:3-45` |
| P3 | `skills/execute/SKILL.md:24` |
| P4 | `skills/appdev/SKILL.md:12` |
| P5 | `skills/appdev/SKILL.md:24` |
| P6 | `openspec/changes/archive/2026-12-24-add-appdev/design.md:41` |
| P7 | `openspec/specs/machine-handoff/spec.md:9-165` |

- P1 `design.md:39` — "`handoff-state.sh` sources `common.sh` and has two forms: no arguments, or `<returned-commit> <sent-commit>` … exits 1 on a refusal and 2 on bad arguments" — planned `skills/plan/scripts/handoff-state.sh`, test in `tasks.md:7`.
- P2 `design.md:38` — "`references/handoff.md` with the rules and three templates. App rules stay in `skills/appdev/SKILL.md`, which fills the templates" — the pattern copied here.
- P3 `design.md:37` — "a caller that names task groups gets only those" — planned sentence in `skills/execute/SKILL.md` step 2; requirement "Turn covers only its named groups".
- P4 `design.md:36` — "Group headings carry `[linux]`, `[windows]` or `[mac]`" — the placement tags.
- P5 `design.md:35` — "`nproc`, `uptime`, `free -h`, `df -h .`, a GPU query only when relevant … Swap in use counts as pressure".
- P6 `design.md:41` — "`add-gamedev` depends on it … adding its LFS check there. `add-gamedev` also adds the `appdev gamedev` guard pair and names each skill in the other's description".
- P7 `specs/machine-handoff/spec.md` — verified and returned commits, one writer, own checkouts, stand-alone prompts, return evidence, corrections, user-controlled machines, separate push and merge, reported models, named groups.

## Goals / Non-Goals
**Goals:**
- One game skill holding only game rules, on top of the shared handoff.

**Non-Goals:**
- A second handoff script, template file or change to execute — P1 to P3 cover it.
- Setting up a Mac or any Apple build — reopen when the user calls a Mac ready.
- A capacity script, thresholds or stored machine profile — reopen when placements prove wrong in practice.
- One shared placement text for apps and games — reopen when a third skill places work, or the two drift apart.
- Engine commands or engine-specific text in the skill (they belong in E7 or an installed engine skill) — reopen when the same engine rule is needed in several games and no installed skill has it.
- Captures in the repository — reopen when a game wants image baselines.
- Submodules in the handoff check — reopen when a game repository uses them.

## Decisions
- **Stacked on the parent branch** (P6). `add-appdev` is ready when its check and review passed, its specs are folded and its pull request is open at the pushed tip. Then, in this worktree: `git fetch origin +refs/heads/feat/appdev:refs/remotes/origin/feat/appdev`, `git merge --ff-only origin/feat/appdev` (this branch has no commits of its own yet), write the full commit ID as `` - Parent tip: `<id>` `` above, and run task 1.1. Lost: waiting for the parent on `main`, which rules out previewing both pull requests.
- P1 to P7 stay as the checklist: task 1.1 compares each with the parent's code and `openspec/specs/machine-handoff/spec.md` and adds the actual line. Moved lines or wording are noted; a different meaning stops the work and goes to the user.
- `<base>` is `feat/appdev` in execute, review and pr-ready. This change is a stack on another change, not a split of its own, so it folds its own specs and closes its own issue.
- The parent's tip moves before the merge → with everything committed, `git rebase --onto origin/feat/appdev <recorded tip>`, record the new tip, rerun task 1.1's command and the check. A fast-forward or rebase that refuses is reported; nothing is stashed, reset or forced to get past it.
- Merge order: parent first, only on the user's word, through pr-ready, which retargets this pull request to `main` and prints its rebase (`skills/pr-ready/scripts/merge-pr.sh:41`). This one is never merged into `feat/appdev`.
- **No overlap with `machine-handoff`.** Its requirements are cited, not restated (P7). This change only ADDs the LFS requirement there: "only when" in "Handoff names a verified commit" allows a further condition, so nothing is MODIFIED.
- LFS goes in the shared script and `handoff.md`, not in the game skill, so an app that uses LFS gets it too (P1, E9). The script prints whether LFS is used, which the outbound prompt passes on.
- `skills/gamedev/SKILL.md` fills the shared templates like appdev does (P2): engine and version, scenario to play and views go in the checks; version mismatch and unknown licences in the stop conditions; captures in the return format. The receiver needs neither this skill nor the script.
- Placement: hard platform or tool need → GPU, interactive or capture need → everything else on the server. It uses appdev's tags and capacity commands (P4, P5), with `[linux]` as the server and `[windows]` as the workstation, and reads capacity again right before a heavy task starts.
- Each machine runs execute with its named groups (P3); the last run, on the server, takes the open boxes and marks the change done.
- Appearance and required platform checks are task boxes; optional platform checks are Non-Goals in the game's plan (E2).
- Compare the whole project from any directory, excluding the spec fold: `git diff --stat <captured-commit> HEAD -- ':/' ':(top,exclude)openspec'` (E3).
- The skill has no `allowed-tools` (E4). All text is written new, so `NOTICE` does not change.

## Risks / Trade-offs
- A rewrite of the parent after its preview makes the recorded tip stale; this branch must then move before it is pushed again.
- Most requirements are instructions checked as text; only the commit and LFS checks are enforced by code.
- An LFS object that never reached the server shows up on the receiving side, as a pointer, not at push time.
- Execute checks each commit in a fresh worktree, so an engine may re-import its assets per commit on the workstation.

## Open Questions
