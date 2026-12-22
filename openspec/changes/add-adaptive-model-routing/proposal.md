# Proposal

Status: approved
Issue: diblaze/solo#52

## Why
In OpenCode each role has one model per tier, so solo cannot use GPT for one task group and Claude for the next, or try a cheaper model first. Which model suits which work differs per user and changes with each release, so the choice belongs in the user's configuration, not in skill text.

## What Changes
- In OpenCode, solo picks the agent for exploring, planning, each task group and reviewing from the user's ordered model preferences for that kind of work.
- Preferences are optional `route` lines in the existing `solo-models` file: role, context (a level or the user's own label such as `ui`), model with its variant, and an optional `ask`. The installer builds an agent for each.
- Each routed dispatch prints the agent, model and a one-line reason. The user can override it by family, model or agent.
- An unavailable model moves to the next preference, a failed check moves up one level once, and a scope blocker never changes the model.
- Fable still needs the user's yes on every path, also when a route names it.
- Reviewer routes only choose within the family that did not edit. Approval, verification and named reviewers stay as they are.
- Unchanged: an install without `route` lines, and Claude Code.

## Capabilities
### New Capabilities
- `model-routing`: how a role's agent is picked per task in OpenCode, explained, overridden and escalated
### Modified Capabilities
- `opencode-install`: adds an agent per configured route
- `agent-tiers`: the tier rules give way to a configured route; the largest-tier consent covers every role and route
- `cross-family-review`: the fallback order includes reviewer routes
- `plan-gate`: a planner route decides who writes the plan in OpenCode

## Impact
- New `skills/plan/scripts/routes.sh` and `routes.test.sh`, registered in `lefthook.yml`, `.github/workflows/ci.yml`, `AGENTS.md`, `skills/plan/scripts/AGENTS.md` and `README.md`.
- Changed: `opencode/install.sh`, `skills/review/scripts/editors.sh`, their tests, `tests/guards.test.sh`, and the skills that dispatch an explorer, planner, implementer or reviewer.
- No new dependency or migration. Users rerun the installer after adding a route to a model it has not built yet.
- Estimate: about 650 changed lines, one PR. Over 800 at the check → split before the review group.
