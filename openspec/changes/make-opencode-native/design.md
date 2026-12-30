# Design
## Context
- E1 `.github/workflows/ci.yml:43-44` — `npx -y @anthropic-ai/claude-code@2.1.329 plugin validate --strict .` (and again for `plugin.json`) — the only Claude Code download in hooks or CI.
- E2 `lefthook.yml:13-20` — pre-push runs `shellcheck`, `bash scripts/test-suites.sh` and `gitleaks` — no hook runs Claude Code.
- E3 `evals/run.sh:10` — `exec claude plugin eval "$root" …` — the only script that runs `claude`; manual and paid, locked by `tests/guards.test.sh:851`.
- E4 `opencode/install.sh:43` — `catalog="$(opencode models 2>/dev/null || true)"`; `:119` `picked "$1"` runs only without a `solo-models` line — any provider works when mapped, Claude Code is never called.
- E5 `opencode/install.sh:50-69` — `adapt()` is one `sed` that all skill and agent text goes through (callers `:163`, `:168`, `:227`, `:235`, `:236`) — the one place to fix installed text.
- E6 `skills/execute/SKILL.md:34` — `` `effort: "high"` when the group changes how existing code behaves; `model: "opus", effort: "high"` when the group is heavy … in OpenCode those raises are the agents … ``; `:37` `` with `model: "fable"` (in OpenCode the agent `solo/implementer-fable`) `` — installed unchanged.
- E7 `skills/plan/SKILL.md:19` — `` Dispatch `solo:planner` once, `model: "fable"` only on that yes ``; `skills/review/SKILL.md:14` — `` dispatch with `effort: "xhigh"` `` and `and Claude Code never swaps`.
- E8 OpenCode's live `subagent` schema: `agent`, `description`, `prompt`, optional `sessionID` and optional `model`, written `providerID/modelID` or `providerID/modelID#variant` and set only when the user explicitly asks for a model. No `effort` field; effort is the variant. The V2 docs (Tools, Subagent) name only the first three — so `model: "opus"`, `model: "fable"` and `effort: "high"` in E6 and E7 are not valid values there, while the installed agents already pin model and variant (`opencode/install.sh:160,165`).
- E9 `skills/map/SKILL.md:36` — `` Run `…/check-map.sh`; in a plugin repo also `claude plugin validate --strict .`. Both must pass. `` — blocks solo-map in a plugin repository without Claude Code; `:18` — `` must carry frontmatter, and `claude plugin validate --strict` fails. `check-map.sh` refuses them too. ``
- E10 `skills/map/scripts/check-map.sh:74-75` — refuses an `AGENTS.md` under a plugin's `agents/`, `commands/`, `output-styles/` — already covers what a map can break.
- E11 `skills/execute/SKILL.md:55` — `- Claude Code: failed verification → finish inline.`; `skills/standard/SKILL.md:25` — `` Claude Code loads `AGENTS.md` on its own ``; `skills/plan/SKILL.md:19` — `Defaults (also Claude Code):`. The OpenCode rule for a failed check is its own line, `skills/execute/SKILL.md:54`.
- E12 `skills/plan/SKILL.md:22` — `` the dialog hides chat, so the approve option's `preview` carries the plan ``; `skills/ship/SKILL.md:12` — `the summary in the approve option's preview`.
- E13 OpenCode V2 docs, Tools, Question — "Each question has a short header, prompt, and choices"; live option schema: `label` and `description`, no other keys — the plan summary has nowhere to go, and the fallback in E12 needs a rejected call first.
- E14 `opencode/install.test.sh:173-175` — case "Claude-only names replaced" searches the installed tree for five patterns, none of them E6, E7 or E9.
- E15 `tests/guards.test.sh:991-1002` — `versions()` tests a check on temp fixtures, then on the repo — the pattern for the manifest check. `:855-860` scans hooks and CI by `rg`.
- E16 `skills/autopilot/SKILL.md:19` — `Never edit an instruction file or a host permission` — skill and agent sources stay as they are, so the cases in `tests/guards.test.sh` that pin their text and line numbers are not touched.
- E17 `release-please-config.json:11` and `tests/guards.test.sh:1002` — `.claude-plugin/plugin.json` holds the released version for both hosts.
- E18 `README.md:3` — `solo is a Claude Code plugin`; `:221-226` installs by `/plugin`, `:234` "To run solo in OpenCode instead"; `:372` names the CI validation; `:382` gives only `claude plugin update`. `SECURITY.md:9` — `permissions your Claude Code session already has`; `:18` starts with `~/.claude/settings.json`.
- E19 `AGENTS.md:2,4` — `Stack: Claude Code plugin`, `` CI … runs the same plus actionlint and `claude plugin validate --strict` `` — goes stale; this change may not edit it.
- E20 `opencode/plugins/solo-commit-guard.js:44` — `ctx.tool.hook("execute.before", …)` — the guard is already native.
- E21 OpenCode V2 docs, Instructions — a directory's `AGENTS.md` wins over its `CLAUDE.md`, else `CLAUDE.md` is read — skill text naming both files stays right in OpenCode.
- E22 Claude Code plugin manifest reference — `validate` checks manifest types, paths and unknown fields; `--strict` turns warnings into failures — what the offline check has to stand in for.
- E23 `AGENTS.md:4` — `` Check: `lefthook run pre-push --all-files` — must be green before a PR ``; `scripts/test-suites.sh:18,21` lists `tests/guards.test.sh` and `opencode/install.test.sh` — with E2, one command runs every test this change adds.

## Goals / Non-Goals
**Goals:**
- Install, use, check and contribute with OpenCode alone.
- Keep the Claude Code plugin working from the same source.

**Non-Goals:**
- Moving skill sources to OpenCode syntax, or generating the Claude Code plugin from them — reopen when Claude Code support is dropped.
- Renaming or removing `.claude-plugin/` (E17) — reopen with the same trigger.
- New default models or catalog picks outside `solo-models` (E4) — reopen when a user asks for a default for another family.
- An OpenCode runner for the evals (E3) — reopen when OpenCode has a skill-trigger eval command.
- Removing compatibility notes about plugin definition folders (E9, E10) — keep those folders protected on both hosts.
- Rewriting every `/solo:<name>` in the README as `@solo-<name>` — reopen when readers get it wrong despite the naming note.
- Editing skill or agent sources (E16) — reopen when an installer rule cannot express an adaptation.
- Editing `AGENTS.md`, user instructions, host config, permissions or the autopilot policy (E19) — the user decides in group 5.

## Decisions
- **Adapt only in `adapt()` (E5, E16).** The Claude Code text works there and is guarded word for word. Marking or rewriting lines in the skills loses: autopilot may not edit instruction files, and it would put Claude Code at risk. Rules to add:

  | Source | Installed |
  | --- | --- |
  | E6 `model: "opus", effort: "high"`, then `effort: "high"` | `solo/implementer-opus`, `solo/implementer-hard`; the "in OpenCode those raises are" clause goes |
  | E6 implementer with `model: "fable"` (…) | `solo/implementer-fable` |
  | E7 planner, `model: "fable"` only on that yes | `solo/planner` once, or `solo/planner-fable` only on that yes |
  | E7 dispatch with `effort: "xhigh"` | dispatch the raised copy (`--hard` below) |
  | E7 `, and Claude Code never swaps`; E11 `(also Claude Code)` | removed |
  | `skills/map/SKILL.md:13` asks about deleting Claude instruction files | leave them alone; name affected paths at approval and in the report when a new `AGENTS.md` takes precedence (E21) |
  | E9 line 18, `` , and `claude plugin validate --strict` fails `` | removed; the ban on mapping those folders and `` `check-map.sh` refuses them too `` stay |
  | E9 line 36, `` ; in a plugin repo also … Both must pass. `` | `. It must pass.` after the `check-map.sh` command |
  | E11 execute line 55, `- Claude Code: …` | line deleted; the OpenCode rule on line 54 stays |
  | E11 standard, `Claude Code loads` | `OpenCode loads`; warn at confirmation when creating `AGENTS.md` would displace fallback instructions (E21) |
  | E12 preview wording in plan and ship | plan printed in chat first, path in the approve option's `description`; the "Question rejected for its preview" sentence goes |

- **Raises go by agent ID, never by the `model` parameter (E8).** The installed agent pins model and variant, and the consent and routing rules check that agent. The parameter stays what OpenCode makes it, an explicit user override with a full model ID; this change adds no use of it.
- **The installed tree is tested for leftovers (E14).** A reworded source that a `sed` rule no longer matches then fails the check instead of reaching a user.
- **Offline manifest check in `tests/guards.test.sh`, in E15's fixture style.** It runs in both hooks and CI. A separate Claude Code workflow, manual or not, loses: it keeps the download in the repository's CI. The full validation stays as a documented local command for people who have Claude Code.
- **The manifest check allows exactly the fields solo uses.** A new field fails until someone updates the list, which stands in for the strict unknown-field warning (E22) without copying Claude Code's schema.
- Include manifest and workflow changes in the pre-commit test paths (`lefthook.yml:8`) so those edits also run the offline guards (E2, E15).

## Risks / Trade-offs
- The offline check knows less than `claude plugin validate --strict` (hook shapes, future schema changes). A break there would reach Claude Code users first. Group 5 offers one manual run; `tests/guards.test.sh:864` still pins the hook block.
- `AGENTS.md:2,4` stays out of date until the user edits it (E19).
- The question and subagent schemas come from live sessions, checked against the V2 docs, with OpenCode 2.6.7 installed. An older client may differ.

## Open Questions
None
