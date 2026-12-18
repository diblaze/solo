# Design
## Context
E1 agents/explorer.md:5 — `model: haiku`; agents/implementer.md:5 `model: sonnet`; agents/planner.md:5 and agents/reviewer.md:5 `model: opus` — one model per role, no `effort:` key anywhere.
E2 agents/explorer.md:4, agents/reviewer.md:4 — `tools: Read, Grep, Glob, Bash`; agents/planner.md:4 `tools: Read, Grep, Glob, Bash, Write`; agents/implementer.md:4 adds `Edit` — the tool lists that decide which OpenCode copies deny edits.
E3 skills/execute/SKILL.md:32 — "`solo:implementer`: sonnet by default; `model: "opus"` when the group is heavy (many files, tricky logic) but still fully specified" — the only per-call raise today; no effort.
E4 skills/execute/SKILL.md:35 — "Fable only after the user approves it … dispatch `solo:implementer` with `model: "fable"`"; skills/plan/SKILL.md:17 — same rule for the planner.
E5 skills/review/SKILL.md:13 — "Dispatch the reviewer agent that the repo's `AGENTS.md`/`CLAUDE.md` or the user's `CLAUDE.md` names for this repo, else `solo:reviewer` … One dispatch" — the single reviewer dispatch; execute (step 9) and pr-ready (section 2) reach it through `/solo:review`.
E6 skills/execute/SKILL.md:8-13 — `hooks: PreToolUse … command: 'bash "${CLAUDE_PLUGIN_ROOT}/skills/execute/scripts/commit-guard.sh"'`; skills/execute/scripts/commit-guard.sh:12-13 — reads `.tool_input.command` and `.cwd` from stdin JSON; exits 2 to block.
E7 skills/execute/SKILL.md:20 and skills/pr-ready/SKILL.md:13 — `` !`git status --short --branch || true` `` load-time injection.
E8 skills/plan/SKILL.md:18 — "send the planner one follow-up via SendMessage"; skills/ship/SKILL.md:13 — "Revise → one SendMessage to the planner".
E9 `AskUserQuestion` in skills/comments:18,20, map:25, standard:21, ship:13, plan:17,19, execute:35, pr-ready:48,53,54; `$ARGUMENTS` in plan:14, investigate:35, review:11, slop:9, map:12, ship:11-12, pr-ready:15.
E10 tests/guards.test.sh:238-246 "Script path is exact" — every script must be named as `${CLAUDE_SKILL_DIR}/…` and "base directory" wording fails; openspec/specs/skill-loading/spec.md "Skill scripts run by exact path" — the same contract.
E11 tests/guards.test.sh:363-372 "Commit guard wired on execute" — checks the exact `hooks:` frontmatter lines.
E12 README.md:8 — "Each one has a narrow job and a fixed model"; README.md:60-63 — Subagents table with a Model column and no effort.
E13 lefthook.yml:8 and :17, .github/workflows/ci.yml "tests" step — the test command lists a new suite must join.
E14 AGENTS.md "Coding standard" — "Tests: … Throwaway git repos in `mktemp -d`, stubs on `PATH` …"; "Don't: commit personal names, domains, hostnames …".
E15 `claude plugin validate --strict .` on a copy of the repo with `effort`, `hard-effort`, `cross-family`, `opencode-tiers` added to agents/reviewer.md: "✔ Validation passed" (Claude Code 2.1.335, run while planning) — extra agent keys are accepted.
E16 OpenCode V2 docs, Agents: agent files in `~/.config/opencode/agents/<name>.md`, "A nested path becomes part of the agent ID: `.opencode/agents/team/reviewer.md → team/reviewer`"; "`model` uses `provider/model` with an optional `#variant`"; read-only example uses `permissions: - action: edit resource: "*" effect: deny`; "Subagents run with fresh context in their own child sessions".
E17 OpenCode V2 docs, Models: "Variant names come from the selected model's current catalog metadata … an unknown variant produces a model-resolution error." `opencode models` (2.4.5) prints one `provider/model` per line and has no flag that lists variants.
E18 OpenCode V2 docs, Skills: global skills in `~/.config/opencode/skills`; "The file path determines the skill ID"; recommended ID pattern `^[a-z0-9]+(-[a-z0-9]+)*$` (no colon); "To load a skill yourself, mention it in your prompt as `@skill-id`"; the skill tool "Provides the skill's base directory".
E19 Parallel check against OpenCode 2.4.5: skill frontmatter other than `name`, `description`, `metadata.opencode/autoinvoke`, `disable-model-invocation` is ignored (`allowed-tools`, `hooks:`, `argument-hint`); no per-skill permission grants; `${CLAUDE_SKILL_DIR}` stays literal; `` !`cmd` `` lines are not run and reach the model raw; `hooks:` needs a server plugin or a permission rule instead.
E20 OpenCode V2 docs, Tools: "`question` pauses execution and presents one or more questions to the user"; subagent: "The call returns immediately with a `sessionID` … Pass the returned `sessionID` to continue that same child conversation"; default nesting depth one.
E21 OpenCode V2 docs, Plugins/Server: `ctx.tool.hook("execute.before", (event) => …)` — "Inspect or replace tool input before execution"; global plugins load from `~/.config/opencode/plugins/` as direct `.js` files; a plugin default-exports an object with `id` and `setup(ctx)`.
E22 OpenCode V2 docs, Agents: Build agent "Tools and access outside the workspace are allowed by default" — no permission backstop for solo's write scripts unless the user adds rules.
E23 openspec/specs/workflow-guards/spec.md "Review goes to the repository's named reviewer" — the named reviewer wins over the plugin's own.

## Goals / Non-Goals
**Goals:**
- Every role has a model and effort tier in both harnesses, raised per dispatch where the work calls for it.
- solo installs into OpenCode V2 from a clone with one command, with no provider, host or account built in.
- In OpenCode, reviews run on another model family than the session.
- Claude Code behavior stays as it is apart from the effort tiers.

**Non-Goals:**
- Model families other than Claude and GPT — reopen when a user maps a third family for review.
- A separate validator agent; the session checks other-family findings itself — reopen when that check lets false findings through in practice.
- Writing the user's `opencode.jsonc` (permissions, default model, providers); the README gives the rules to add — reopen when users ask the installer to manage it.
- Project-level install under `.opencode/` — reopen on request.
- Checking variant names against OpenCode's server API — reopen when a variant error shows up in practice (E17).
- Picking GPT models from the catalog by pattern; GPT tiers come only from the models file — reopen when GPT IDs follow a stable tier pattern.
- OpenCode slash commands per skill; `@solo-<name>` loads a skill (E18) — reopen if users want `/solo/<name>`.
- Running `evals/run.sh` against OpenCode — reopen when OpenCode has a plugin eval runner.

## Decisions
- Effort lives in Claude Code frontmatter (`effort:`), and raises are per-call Agent parameters (`effort:`, `model:`) named in skill text — Claude Code honors both; the alternative, separate agents per effort in Claude Code, would duplicate four prompts (E1, E3, E15).
- Installer-only keys sit in the same frontmatter: `hard-effort:` (raised copy `<role>-hard`), `opencode-tiers:` (copy `<role>-<tier>` at the raised effort, else the base effort), `cross-family: true` (copies `<role>-claude`, `<role>-gpt` and their `-hard`). One source per role; Claude Code accepts the keys (E15). Lost: a separate OpenCode agent directory, which would drift from the Claude prompts.
- Tiers keep Claude Code's alias names (`haiku`, `sonnet`, `opus`, `fable`) as abstract tier keys, so the installer reads `model:` as written. `haiku`, `sonnet`, `opus` are required; `fable` is optional.
- Models file `~/.config/opencode/solo-models`, lines `<key> <provider/model>`, keys `<tier>` (base agents) and `<family>.<tier>` (family copies). Missing `<tier>` → newest catalog line whose model part matches `claude-<tier>-<n>` (any prefix such as a region), at exactly one provider, version-sorted. A value with `#` is refused: the variant comes from the role's effort. Lost: hard-coded defaults (provider-specific), and installer flags (nothing remembers them across reruns).
- Variant = Claude Code effort name, written as `model: <provider/model>#<effort>` (E16). Not verified per model (E17); see Risks.
- Skill and agent text is adapted at install time with one fixed token map; the source keeps `${CLAUDE_SKILL_DIR}`, `!` lines and Claude tool names, so the "Script path is exact" guard and the skill-loading spec stay as they are (E10, E19). Map: `${CLAUDE_SKILL_DIR}/../<s>/` → `<config>/skills/solo-<s>/`; `${CLAUDE_SKILL_DIR}/` → `<config>/skills/solo-<this>/`; `` !`cmd` `` line → "First run `cmd` and read its output."; `AskUserQuestion` → "the question tool"; `SendMessage` → "the subagent tool with that child's sessionID"; `$ARGUMENTS` → "the request's arguments"; `/solo:<skill>` → `@solo-<skill>`; `solo:<role>` → `solo/<role>`; other `solo:<skill>` → `solo-<skill>`. Found while building: the scripts source `../../plan/scripts/common.sh`, so installed scripts get `../../<s>/scripts` → `../../solo-<s>/scripts`; `*.test.sh` and `scripts/AGENTS.md` are not installed; the two `SendMessage` sentences get phrase-level rules so they still read as sentences. Lost: neutral `<skill-dir>` wording in the source, which works in both harnesses (E19) but rewrites every skill, the guard and the spec, and lets the model build paths a Claude Code allow rule may not match.
- Skill IDs `solo-<name>` (no colon allowed, E18; the prefix avoids clashes with other skills); agents under `agents/solo/<role>.md`, so their IDs are `solo/<role>` (E16).
- Roles whose tools hold neither Edit nor Write get `edit` denied (explorer, reviewer); the planner keeps Write as in Claude Code (E2).
- Skills and agents are built in a sibling temp directory and swapped in whole after every role resolved, so a refusal leaves the previous install (spec "Required tier missing refused"). A `.solo` manifest in the skills directory lists what the installer wrote, so removed skills are deleted and other skills are never touched.
- Commit guard: `opencode/plugins/solo-commit-guard.js`, copied to `~/.config/opencode/plugins/`, registers `execute.before`; for the shell tool it feeds `commit-guard.sh` (found at `../skills/solo-execute/scripts/` from the plugin file) the same JSON Claude Code sends, and on exit 2 replaces the command with one that prints the guard's message and exits 2 (E6, E21). Any error leaves the input unchanged. It is always on in OpenCode, where Claude Code turns it on when execute loads; the guard only refuses what execute forbids anyway. Lost: a permission rule, which cannot read repository state.
- Explicit OpenCode agent names in skill text where Claude Code passes per-call parameters: execute's routing table (`solo/implementer-hard`, `solo/implementer-opus`, `solo/implementer-fable`), plan step 3 (`solo/planner-fable`), review step 3 (`solo/reviewer-hard`, family copies). The token map cannot turn a parameter into an agent ID reliably.
- Family detection: the session's model ID as the harness states it in the system prompt; contains `claude` → Claude, `gpt` → GPT, else unknown. Named reviewer (E23) wins.
- Large diff = more than 400 changed lines in the diff review step 1 picked: `git diff --shortstat <ref>...HEAD` when committed, else `git diff --shortstat HEAD` plus the lines of untracked files; half the PR limit; lost: tying it to file count.
- Two stacked PRs (estimate about 1,040 lines): PR 1 effort tiers and the installer, PR 2 the guard plugin, OpenCode agent names in skill text, cross-family review and the fold. The four-step order from the request is kept; four PRs would put three under 300 lines.

## Risks / Trade-offs
- Overlap with the branches `fix/notice-and-small-fixes` and `feat/review-discipline-rules`, both planned in parallel: they also edit `skills/plan/SKILL.md`, `skills/review/SKILL.md` and `agents/reviewer.md` (review steps 3–4, reviewer frontmatter, guards cases). Whichever lands later rebases and re-runs `tests/guards.test.sh`; the review step 4 finding check here may duplicate a reviewer-discipline rule there and should merge into one line.
- A variant named after a Claude Code effort may not exist for a mapped model (E17); the dispatch then fails with a model-resolution error. Review falls back to the default reviewer on a model error; other roles fail loudly. The README says to rerun the installer with a different model.
- The `execute.before` event shape for the shell tool (`event.tool`, `event.input.command`, `event.input.workdir`) is documented only by example (E21). The Node test drives the plugin with a fake context, so it can pass while real OpenCode differs; task 3.4 is a manual check in a live session.
- OpenCode's default agent allows shell without asking (E22), so the dry-run and question gates in skill text are the only stop before a push or merge; the README gives `ask` rules for the write scripts.
- The token map covers the names solo uses today. A new Claude-only name added to a skill later reaches OpenCode raw; the installer test fails on any `${CLAUDE_`, `` !` `` line, `AskUserQuestion`, `SendMessage`, `$ARGUMENTS` or `solo:` left in installed text, which catches the known ones only.
- Unverified: whether OpenCode substitutes `$ARGUMENTS` inside a skill body, because the skills docs do not say; the map replaces it either way.
- Unverified: per-call `effort` on the Agent tool needs Claude Code 2.1.292 or newer (prior research, not re-checked); CI pins 2.1.329.

## Open Questions
None open. Answered at approval:
1. The finding check in review step 4 runs only after an other-family review, not in Claude Code.
2. The reviewer is raised to xhigh above 400 changed lines.
3. Models come from the models file `~/.config/opencode/solo-models` (`<key> <provider/model>` lines), not installer flags.
4. The OpenCode permission rules (ask for the write scripts, deny secret reads) are documented in the README; the installer does not edit the user's OpenCode config. Per-agent permissions inside the generated agent files stay.
