# Proposal

Status: approved
Issue: diblaze/solo#43

## Why
solo runs only in Claude Code, so every review runs on the same model family that wrote the code, and every role has one fixed model with no effort tier. OpenCode can reach other model families; running solo there lets a review come from a different family than the session, and both harnesses get a model and effort tier per role.

## What Changes
- Run solo in OpenCode too, with effort tiers per role and cross-family review
- Each agent carries an effort tier (explorer medium, implementer medium, planner and reviewer high). Execute raises the implementer to high effort for a group that changes existing behavior and to the large tier at high effort for a heavy group; review raises the reviewer to xhigh effort on a large diff.
- A new `opencode/install.sh` installs solo into OpenCode: every skill as `solo-<name>` with its text adapted (absolute script paths, load-time reads as first steps, the question tool, subagent follow-ups by session ID, OpenCode skill and agent IDs), and one OpenCode agent per role and tier generated from the Claude Code agent frontmatter.
- Models come from the user: a models file maps each tier to a provider and model, else the newest matching catalog model from `opencode models`. Nothing provider-specific is built in.
- The commit guard runs in OpenCode as a server plugin.
- In OpenCode, review dispatches a reviewer from the other model family than the session (Claude session → GPT reviewer, GPT session → Claude reviewer), and the session checks each finding against the code before fixing it.
- Claude Code behavior is unchanged apart from the effort tiers.

## Capabilities
### New Capabilities
- `agent-tiers`: the model and effort tier each role runs at, and when a dispatch raises it
- `opencode-install`: installing solo's skills and agents into OpenCode and choosing their models
- `cross-family-review`: picking a reviewer from another model family than the session, and checking its findings
### Modified Capabilities
- `workflow-guards`: adds a requirement that the commit guard also runs in OpenCode

## Impact
`agents/*.md` frontmatter (new keys `effort`, plus installer-only `hard-effort`, `opencode-tiers`, `cross-family`, which `claude plugin validate --strict` accepts); skill text in `skills/execute`, `skills/review`, `skills/plan`, `skills/ship`; new `opencode/install.sh`, `opencode/install.test.sh`, `opencode/plugins/solo-commit-guard.js` and its Node test; `tests/guards.test.sh`; `lefthook.yml` and `.github/workflows/ci.yml` gain the two new test commands (Node joins the test tools); `README.md` (with the OpenCode permission rules), `SECURITY.md`, `AGENTS.md`. No new dependency in Claude Code; the OpenCode installer needs `bash`, `awk` and `opencode`, the guard needs `jq` as it does today, and the plugin test needs Node. Estimate about 1,040 counted lines, so it ships as two stacked PRs: PR 1 about 610 lines (effort tiers, installer), PR 2 about 430 lines (commit guard plugin, OpenCode agent names in skill text, cross-family review, spec fold).
