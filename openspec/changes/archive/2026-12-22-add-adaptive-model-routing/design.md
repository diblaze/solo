# Design

## Context
- E1 `opencode/install.sh:73` — `awk -v k="$1" '$1 == k {print $2; exit}' "$models"` — one model per tier key; an unknown first word such as `route` is ignored, so old and new lines share the file. `:94` reads `region` the same way.
- E2 `skills/review/scripts/editors.sh:187` — `test("^(claude|gpt)\\.[^.]+$")` — the family parser also ignores `route` lines, and takes any `<family>.<word>` line as an alias.
- E3 `opencode/install.sh:133` — `family_of()` — looks up only `<family>.<tier>`, so a routed model, which has no tier, needs the any-tier rule of E2.
- E4 `opencode/install.sh:143` — `agent <src> <id> <model> <effort> [family]` — already writes an agent for any model and variant, including `#default`, with edits denied for read-only roles.
- E5 `opencode/install.sh:226` — `^solo(-[a-z0-9-]+(\.js)?|/[a-z0-9-]+\.md)$` — the manifest accepts new agent names and deletes stale ones. Everything is built in a temp directory before the swap, so a refusal changes nothing.
- E6 `opencode/install.sh:201` — `s|\.\./\.\./([a-z0-9-]+)/scripts|../../solo-\1/scripts|g` — one skill's script can call another's by relative path after install.
- E7 `skills/execute/SKILL.md:34` — "`effort: "high"` when the group changes how existing code behaves; `model: "opus", effort: "high"` when the group is heavy" — the levels already exist in prose. `:35` keeps ambiguous and auth/money/data-loss work on the main thread.
- E8 `skills/execute/SKILL.md:37` — "No yes, no Fable." — and `skills/plan/SKILL.md:17` "Fable only with the user's yes" — the consent rule to keep.
- E9 `skills/execute/SKILL.md:44` — "`blocked`, a spec mismatch, or a failed verification → `git reset -q`, then do the group inline; never re-dispatch with a looser spec." — three causes, one reaction; this change splits them.
- E10 `skills/execute/SKILL.md:41` — "For every child (even read-only or blocked), wait for completion … then run `…editors.sh record <base> <child-sessionID>`" — attribution reads the child's turns, so it holds for any agent.
- E11 `skills/review/scripts/editors.sh:26` — `^solo/reviewer(-claude|-gpt)?(-hard)?$` — and `:203` `for suffix in "" -claude -gpt` — reviewer picking knows only the family copies and one `--failed`.
- E12 `skills/review/scripts/editors.sh:222` — `$installed[$failed].model != .model` — a failed model is never retried; `:229` computes `ask` from gap, overlap and missing families.
- E13 `skills/review/SKILL.md:14` — "A named reviewer is never swapped for a family copy, and Claude Code never swaps."
- E14 Explorer dispatches: `skills/plan/SKILL.md:16`, `skills/execute/SKILL.md:33`, `skills/standard/SKILL.md:18`, `skills/brainstorm/SKILL.md:25`, `skills/docs/SKILL.md:12`, `skills/investigate/SKILL.md:24`, `skills/gap-analysis/SKILL.md:23`, `skills/map/SKILL.md:22`. Implementer: `skills/map/SKILL.md:32`; `skills/tdd/SKILL.md:30` and `skills/refactor/SKILL.md:33` use execute step 4's recipe.
- E15 `opencode/install.test.sh:432` — every `` `solo/<name>` `` in skill text must be an installed agent, so skill text cannot name routed agents.
- E16 `opencode/install.test.sh:11` — a stub `opencode` serving a catalog file; `skills/review/scripts/editors.test.sh:161` installs into a temp config and runs the installed script. Both patterns are offline.

## Goals / Non-Goals
**Goals:**
- The model judges the work (role, level, label); a script turns that into an agent.
- Preferences live only in the user's file. Skill text names no model beyond the existing Fable rule.

**Non-Goals:**
- Learning from past results — reopen when groups' picks and check results are stored somewhere.
- Built-in or suggested rankings — reopen when learning exists.
- Checking that a variant exists for a model — reopen when `opencode models` lists variants in stable output.
- Routing the main session's own work (tests, inline fallback, verification) — reopen when OpenCode lets a skill switch the session's model.
- Per-repository preferences — reopen when a repository needs different models than the user's file.

## Decisions
- Format: `route <role> <context> <provider/model>#<variant> [ask]` in `solo-models`, order = preference. A context is `light`, `normal`, `hard`, `heavy` or a label `[a-z][a-z0-9-]*`; reviewers take `normal` (400 changed lines or fewer) and `hard` only. A second config file lost: tiers, aliases and routes describe the same models (E1, E2).
- The variant is required (`#default` for none). It makes cheaper efforts an explicit choice, and lets an agent be found by its `model:` line without a second copy of the effort rules.
- A line is standing approval for its model, except a guarded one: an ID containing `fable`, the model on the `fable` line, or a line marked `ask` (E8).
- Agents are named `solo/<role>-<provider>-<model>-<variant>`, lowercased, other characters turned into `-`. Position-based names lost: reordering would change what a name means. The subagent tool's model parameter lost: OpenCode reserves it for an explicit user request, and reviewers are verified by agent.
- One new read-only script, `skills/plan/scripts/routes.sh`. `list <role>` prints one JSON line per route. `pick <role> <level> [--label <l>] [--skip <agent>]… [--failed <agent>]… [--use <family|model|agent>]` prints `{agent, model, family, context, ask, reason, skipped}`; `agent: null` with exit 0 means no pick, exit 2 means bad input. It is stateless: the caller passes what was tried. It only returns agents listed in the manifest. Prose rules alone lost: they cannot be tested.
- `--skip` (provider error or declined) drops every agent on that model. `--failed` (check failed) drops only that agent and searches higher levels; two `--failed` return none. Both combine, so an unavailable escalation target moves on without a second escalation.
- `--use` searches the context's routes, then the role's other routes, then its remaining agents by name. It cannot be combined with `--skip` or `--failed`: a failed override goes to the user. Naming Fable in the request is the yes (E8).
- Levels: implementer light = mechanical, normal = only new code, hard = changes existing behavior, heavy = many files or tricky (E7). Planner light = three files or fewer, normal = more, hard = needs an explorer, heavy = where Fable would be proposed today. Explorer light = one lookup, normal = one area, hard = across areas.
- An escalated implementer continues on the current tree with the same spec plus the failing output; the index baseline stays, and the failed child is recorded first (E9, E10).
- `editors.sh route` puts `routes.sh list reviewer` entries of the wanted family and size before the family copy and the default. `--failed` repeats. `ask` is also true for a guarded pick, listed in `consent`. `pick reviewer` is refused, so there is one way to get a reviewer (E11, E12, E13).

## Risks / Trade-offs
- Routing groups of one branch to both families makes its editors mixed, so the review asks for approval under the existing rule → README says so; see Open Questions.
- The level is still the session's judgment → the printed reason shows it, and the user can override.
- Telling a provider error from a bad result relies on the child's visible failure → unclear counts as a failed check, which is bounded to one escalation.
- A model whose variant does not exist fails at dispatch → it is treated as unavailable and the next preference is used.

## Decision on mixed editors
- Follow the user's preferences per task group. When both families edit the branch, keep the existing review approval question.
