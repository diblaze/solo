# Design
## Context
- E1 `skills/execute/SKILL.md:23` — "`Status: approved` in `proposal.md` required; otherwise stop"; `skills/plan/SKILL.md:22` — "Nothing else edits until then" — approval already travels in the change folder.
- E2 `skills/execute/SKILL.md:24` — "One invocation builds one PR … Steps 4–10 then cover only that PR's groups"; `:27` — "Work `tasks.md` top to bottom, exactly"; `:60` — "leave its boxes unticked" — a partial run exists only for stacked PRs.
- E3 `skills/plan/scripts/set-status.sh:18-21` — "unticked tasks above; not done" — an open box already blocks `done`; `skills/pr-ready/SKILL.md:39` refuses the fold on it.
- E4 `README.md:229` — editor records "do not travel to another clone"; `openspec/specs/editor-evidence/spec.md`, "Unattributed content is unknown"; `skills/review/SKILL.md:19` — "unknown or mixed editors … AskUserQuestion before dispatch".
- E5 `skills/pr-ready/SKILL.md:50,55` — separate questions for push and merge; `:34` folds `--fixup` commits.
- E6 `AGENTS.md:7` — "shared checks live in `skills/plan/scripts/common.sh`"; `skills/plan/scripts/AGENTS.md:5` — "plus the shared `gh`/`git` scripts" — the existing home for cross-skill scripts.
- E7 `tests/guards.test.sh:447-451` — every `skills/*/` needs an eval case; `opencode/install.sh:220-236` — every `skills/*/` needs a `SKILL.md` — a `skills/shared/` folder breaks both.
- E8 `opencode/install.sh:56` rewrites `${CLAUDE_SKILL_DIR}/../<skill>/<path>`; `:225-227` adapts `references/*.md`; `:66` turns `/solo:x` into `@solo-x` — shared text installs without installer changes, but must not hold host command syntax.
- E9 `tests/guards.test.sh:384-399` — "allowed-tools is not exactly" — a skill with no `READONLY` entry pre-approves nothing.
- E10 `tests/guards.test.sh:464,473,482` — boundary pairs, chaining pairs, and "no skill named" for a grader against a skill that does not exist.
- E11 `skills/standard/SKILL.md:28-37` — `## Coding standard` holds stack and check command per repository.
- E12 Registries: `lefthook.yml:9,18`, `.github/workflows/ci.yml:35-48`, `AGENTS.md:6`, `README.md:7,28-52,97-118`, `skills/AGENTS.md:8-28`, `skills/plan/scripts/AGENTS.md:8-20`, `evals/run.sh:3`, `.claude-plugin/plugin.json:4`, `.claude-plugin/marketplace.json:9`.
- E13 `skills/pr-ready/scripts/open-pr.test.sh:4-41` — throwaway repo with a local bare origin; `evals/brainstorm/` — prompt and grader shapes.
- E14 `git ls-files skills/gamedev '*handoff*'` prints nothing on the base (`efe5c09`). `add-gamedev` is an unmerged draft on another branch.
- E15 `AGENTS.md:4` — "Check: `lefthook run pre-push --all-files` — must be green before a PR".

## Goals / Non-Goals
**Goals:**
- One framework-independent app skill, and one handoff that a game skill can use unchanged.

**Non-Goals:**
- Mac setup, signing or store release — reopen when the user calls a Mac ready.
- SSH, remote sessions, remote probes, runners or a scheduler — reopen when copying prompts is the measured bottleneck.
- A machine or capacity config file — reopen when a second workstation makes asking repetitive.
- A capacity script — reopen when the plain commands give wrong placements.
- Moving editor records between clones — see Open Questions.
- Framework recipes in the skill — they belong in E11.
- Git LFS checks — `add-gamedev` adds them to the shared script; reopen here when an app repository needs them sooner.
- Captures in the repository, or mandatory approval of looks — reopen when a plan asks for image baselines or a visual sign-off.

## Decisions
- Placement order: hard platform or tool need, then Linux, then current capacity for heavy or uncertain work. A faster workstation is no reason to move a task. Rejected: all UI on Windows, which adds a handoff to ordinary code.
- Capacity is read with the system's own read-only commands (`nproc`, `uptime`, `free -h`, `df -h .`, a GPU query only when relevant), on the current machine only, at placement time. Swap in use counts as pressure. The Windows side reports its own limits in the return. No thresholds or hardware facts are stored: they go stale.
- Group headings carry `[linux]`, `[windows]` or `[mac]` before any `(PR n, ~N lines)` tag. UI code and its headless tests stay in one Linux slice; a Windows group usually only runs checks and returns the same commit, and Linux ticks its boxes after accepting the return. So machine placement does not split commits by layer.
- `/solo:execute` step 2 gains one sentence: a caller that names task groups gets only those, treated like an earlier PR of a stack (E2). Rejected: a stacked PR per machine, which multiplies PRs for small changes.
- Generic parts go straight to `skills/plan/` (E6, E7): `scripts/handoff-state.sh` and `references/handoff.md` with the rules and three templates. App rules stay in `skills/appdev/SKILL.md`, which fills the templates.
- `handoff-state.sh` sources `common.sh` and has two forms: no arguments, or `<returned-commit> <sent-commit>`. It reads the remote with `git ls-remote`, writes nothing, exits 1 on a refusal and 2 on bad arguments. It is not pre-approved (E9).
- The outbound prompt embeds the return format and uses plain git, so the receiver needs Solo's execute skill but neither this skill nor its script. The receiver only adds commits; fixes to received work are `--fixup` commits that pr-ready folds (E5).
- **This change lands first** (E14): it creates the shared handoff, and `add-gamedev` depends on it, reusing `skills/plan/scripts/handoff-state.sh` and `skills/plan/references/handoff.md` and adding its LFS check there. `add-gamedev` also adds the `appdev gamedev` guard pair and names each skill in the other's description, which is impossible before both exist (E10). Rejected: gamedev first, which would mean moving its copies afterwards.
- Evals: the static guards run in the check. `bash evals/run.sh --case appdev --runs 1`, then the plan, execute and pr-ready cases, is paid and runs only on the user's yes, so it is not a task box.

## Risks / Trade-offs
- Most rules are instructions checked as text; only the commit check is enforced by code, and text guards do not prove a model follows them.
- The final review of work edited on two machines asks for approval every time, because the evidence stays in the other clone (E4).
- Free capacity can change right after it is read; limited parallelism is the only protection.

## Open Questions
Resolved: the user approved asking for confirmation whenever cross-machine attribution cannot be verified.
