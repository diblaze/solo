# Proposal

Status: approved
Issue: diblaze/solo#72

## Why
Someone who runs only OpenCode should be able to install, use, check and contribute to solo without installing or downloading Claude Code. The installer already works that way, but CI downloads the Claude Code CLI on every run, some installed skills still give Claude Code-only instructions, and the docs treat OpenCode as the second choice. Dropping the requirement also removes one third-party CLI from the standard path.

## What Changes
- Make solo work fully in OpenCode without Claude Code
- Installed skills name the OpenCode agent for each raised dispatch instead of Claude Code's bare model names (`opus`, `fable`) and separate `effort` parameter. OpenCode's optional `model` parameter takes a full `provider/model#variant` and is for an explicit user override only.
- Installed skills leave out steps that need the Claude Code CLI. Mapping a plugin repository in OpenCode needs only solo's own map check.
- In OpenCode the plan is printed in chat before the approval question, because its question tool has no option preview.
- Hooks and CI check the plugin manifests and the skill and agent headers offline, and neither run nor download Claude Code. `claude plugin validate --strict` becomes an optional manual check.
- README and SECURITY.md lead with OpenCode. The Claude Code plugin stays supported as an optional install.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `directory-map`: warn before a new OpenCode map takes precedence over existing `CLAUDE.md` instructions and report affected paths
- `opencode-install`: adds that installing needs no Claude Code, that raises are named as installed agents, and that Claude Code-only steps are left out
- `plan-gate`: the approval summary goes in chat where the question tool has no option preview
- `solo-checks`: adds that hooks and CI need no Claude Code and check manifests and headers offline

## Impact
- Code: `opencode/install.sh` (text adaptation only), `.github/workflows/ci.yml` and the test trigger in `lefthook.yml`. No skill or agent source changes, so Claude Code gets the same text as before.
- Tests: `opencode/install.test.sh`, `tests/guards.test.sh` (now needs `jq`, as most suites do).
- Docs: `README.md`, `SECURITY.md`.
- Unchanged: `solo-models`, agent IDs, tiers and routing, reviewer independence, permissions, the commit guard, `.claude-plugin/`, the release flow. No migration; OpenCode users rerun the installer.
- Estimate: about 220 changed lines, one PR.
