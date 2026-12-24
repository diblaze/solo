# Design
## Context
E1 skills/plan/scripts/routes.sh:2 — `# Read-only OpenCode preferences.` — the picker stays read-only; it cannot know a result.
E2 skills/execute/SKILL.md:51 — `Run the verification yourself. On success tick` — the only point where an attempt's result is known.
E3 skills/execute/SKILL.md:54 — `repeat the pick with `--failed <agent>`` — escalation is a new dispatch; so is a provider-error retry (skills/execute/SKILL.md:50 `resume at step 2 with the next eligible pick`).
E4 skills/review/scripts/editors.sh:108 — `def review:` — `verify` already reads the reviewer's final text and matches `(CRIT|WARN|CUT)` lines (:113).
E5 skills/review/scripts/editors.sh:194 — `{editors: ([.[].models[]] | unique | map(...` with `unknown:` paths — editor set is per branch, not per group.
E6 skills/review/scripts/editors.sh:203 — `bash "$dir/../../plan/scripts/routes.sh"` — sibling-script call the installer rewrites (opencode/install.sh:232 `\.\./\.\./([a-z0-9-]+)/scripts`). `dir` is set only for `route` (:21).
E7 `opencode api get /api/session/<id>` and `/message?type=assistant` (v2.6.7, keys inspected) — session has `agent`; each assistant message has `model:{providerID,id,variant}` and `time:{created,completed}`.
E8 skills/review/scripts/editors.sh:100-136 — cursor paging, reduced in `jq` before anything leaves the pipe.
E9 skills/plan/scripts/routes.sh:40 — installed role files are `agents/solo/<role>[-…].md` with one `model:` pin (:47).
E10 skills/review/scripts/editors.test.sh:8 — isolates `XDG_CONFIG_HOME` only; :17 logs every API call.
E11 tests/guards.test.sh:840 — skills/AGENTS.md cites the line of execute's child-record step (skills/execute/SKILL.md:50).
E12 README.md:103 — `routes.sh list <role>` script table row; :121 `Tests:` list.
E13 README.md:118 — `verify` ... `Neither writes evidence.` — outdated once `verify` records an outcome.
E14 lefthook.yml:18 — pre-push `tests` run line listing each test script.

## Goals / Non-Goals
**Goals:** passive record of implementer attempts and reviews; counts on demand; near-zero context cost (one silent command per dispatch).

**Non-Goals:**
- Preference suggestions or automatic route changes — reopen when one level and label has at least 10 first attempts for each of two models
- Inline (main-session) groups, explorer and planner runs: no check result or clean boundary — reopen when the user needs to compare them
- Review level (diff size) — reopen when reviews need comparing by size
- Confirmed (vs reported) findings, per-group review attribution — reopen when review output is tied to groups
- Tokens and cost — reopen when the user wants cost in a comparison
- Rotation, export, a skill or slash command — reopen when the file passes a few MB or the script path is too awkward

## Decisions
- `skills/plan/scripts/outcomes.sh` accepts `add <session> <level> <pass|fail|blocked|error> [--label l] [--after fail|error]`, `stats` and `clear`. Its internal `review <session> <crit> <warn> <cut> <editor|mixed|unknown> <agent>` command reads reduced turn metadata from standard input so verification needs no extra session reads. Neither `routes.sh` nor `editors.sh record` knows the check result (E1, E2).
- Everything else comes from the session, not from the model's context: agent → selected pin from its installed file; turns → actual models, variants, elapsed (first created to last completed) (E7, E9). Paging as in E8.
- Reviews are recorded inside `editors.sh verify`, no skill text: the `review` filter also counts severity lines; counts are not added to its output; only on a completed review (E4, E6).
- Review entries hold no level: routed and named reviewer agents serve either diff size, so the agent name does not tell it. Passing it from review dispatch through `verify` lost: a CLI and skill change for one column.
- Several editor models count as `mixed`. Name a sole model when no path is new, has an attribution gap or has a blank blob. Otherwise use `unknown`. A known model can have an unknown family, which still blocks independent review (E5).
- One JSON line per entry, appended to `${XDG_STATE_HOME:-~/.local/state}/solo/routing-outcomes.jsonl`, mode 0600. Per user, not per repository: routes are per user and counts grow faster; no repo name is stored.
- ID is a hash of the session ID; `stats` keeps the first entry per ID, so re-verifying does not double count.
- Opt-out is an `outcomes off` line in `solo-models`; other readers ignore it. An environment variable lost: a second switch.
- `add` and `review` always exit 0 and warn on stderr; `stats` and `clear` exit non-zero on failure.
- Execute line goes after step 3's result bullets, not before line 50 (E11).

## Risks / Trade-offs
- Observational data: routes decide who gets which work, so a second preference rarely gets first attempts, and its retries see harder input. Counts only, no ranking.
- `add` depends on the main session calling it; a skipped call is a missing entry, never a wrong one.
- Reported findings include ones later dropped as disproven; `stats` labels them "reported".
- Elapsed is child wall-clock, including test runs and permission waits.
- Variant reported for an agent without a pinned variant is unverified; stored as reported.

## Decision
- Show counts only. Defer suggestions until comparable first-attempt data exists.
