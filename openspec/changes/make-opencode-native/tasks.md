# Tasks
## 1. Skills installed for OpenCode alone
- [x] 1.1 Failing cases in `opencode/install.test.sh` (E14): "Raised dispatch names its agent" (no separate `effort: "…"` and no bare `model: "opus"` or `model: "fable"` in the installed skills and agents, E8; execute names `solo/implementer-hard`, `solo/implementer-opus` and `solo/implementer-fable`, plan names `solo/planner-fable` "only on that yes", review names the raised copy) and "Claude Code-only step left out" (no `claude plugin` in the installed tree and no `Claude Code` outside `solo-map`; `solo-map` still bans mapping `agents/`, `commands/` and `output-styles/`, still says `check-map.sh` refuses them, and still has to pass `check-map.sh`; the installed script refuses an `AGENTS.md` in a plugin fixture's `agents/`, E10; execute keeps its OpenCode rule for a failed check). Watch both fail
- [x] 1.2 Case "Install without Claude Code" in `opencode/install.test.sh` (E4, E20): `claude` and `npx` stubs that log and exit 1, a catalog with only `other/` models, `haiku`, `sonnet` and `opus` mapped to them; assert exit 0, an empty log, all skills, the four roles on the mapped models, the plugin file, and no installed script or plugin with `claude` in command position. It covers existing behavior, so it may pass at once; prove it can fail by calling the stub once from a temp copy of the installer
- [x] 1.3 `adapt()` rules in `opencode/install.sh` for E6, E7, E9 and E11, as in the Decisions table. No file under `skills/` or `agents/` changes (E16); verify: `bash opencode/install.test.sh && bash tests/guards.test.sh`, and `git status --short skills agents` prints nothing

- [x] 1.4 Exercise wrapped shell and JavaScript CLI calls, name the raised reviewer and leave Claude instruction files alone in the installed map preflight (E7, E9, E14, E21). Verify: `bash opencode/install.test.sh`

- [x] 1.5 Test "OpenCode map warns before replacing fallback instructions" and standard's confirmation warning (E21); keep "Repo with CLAUDE.md warned" for Claude Code. Remove the installed implementer's model override hint and test shell and JS command variants (E8, E14). Verify: `bash opencode/install.test.sh` and `bash tests/guards.test.sh`

## 2. Plan approval readable in OpenCode
- [x] 2.1 Failing case "Plan printed before the question in OpenCode" in `opencode/install.test.sh` (E12, E13): installed plan step 5 prints the change path, summary, requirement names, open questions and PR split in chat before the question tool, also on revise; the approve option's `description` holds the path; approve / revise / drop and "Nothing else edits until then" remain; no option preview is named in `solo-plan` or `solo-ship`
- [x] 2.2 `adapt()` rules in `opencode/install.sh` for E12, sources unchanged so the cases "Summary shown in the approval dialog" and "Windows path shown under WSL" in `tests/guards.test.sh` still pass; verify: `bash opencode/install.test.sh && bash tests/guards.test.sh`

- [x] 2.3 Verify "Revise amends and asks again" in the installed and source gate tests (E12, E13): `bash opencode/install.test.sh` and `bash tests/guards.test.sh`

## 3. Checks and CI without Claude Code
- [ ] 3.1 Failing cases in `tests/guards.test.sh` (E15), each on temp fixtures and then on the repo: "Claude Code in hooks or CI refused" (scans `.github/`, `lefthook.yml` and `scripts/` for the command and the package; red today on E1), "Broken plugin manifest refused" (one fixture per defect in the scenario, read with `jq`) and "Broken skill or agent header refused" (one fixture per defect)
- [ ] 3.2 Remove the "plugin manifests" step from `.github/workflows/ci.yml` (E1), keeping the job name `check`; `README.md:130` marks `tests/guards.test.sh` as needing `jq`, and `README.md:372` says CI adds only `actionlint` and gives `claude plugin validate --strict .` as an optional local check; verify: `bash tests/guards.test.sh`

- [ ] 3.3 Test nested marketplace fields, keywords, malformed header values and installer or action references; cover manifest and workflow edits in the pre-commit test glob (E1, E2, E15, E22). Verify: `bash tests/guards.test.sh` and `lefthook run pre-push --all-files`

- [ ] 3.4 Reject unsupported hint prefixes, unknown author or owner fields and Claude Code action variants in `tests/guards.test.sh` (E15, E22). Verify: `bash tests/guards.test.sh`

## 4. OpenCode-first documentation
- [ ] 4.1 `README.md` (E18): the intro names OpenCode first and Claude Code as optional, with one note that `/solo:<name>` is `@solo-<name>` in OpenCode; `## Install` lists the shared tools and the clone and `opencode/install.sh` commands, then links to `## OpenCode` for models and permissions; `### Claude Code (optional)` holds the `/plugin` steps, the zsh setting and the settings link; the OpenCode section says any provider works through `solo-models` and that Claude Code is not needed; `## Releases` adds `git pull` plus a rerun of the installer; the evals line says they need Claude Code (E3). Keep the `#install` and `#opencode` anchors; verify: `rg -n 'solo is a Claude Code plugin|To run solo in OpenCode instead' README.md` prints nothing and `bash skills/map/scripts/check-map.sh` passes
- [ ] 4.2 `SECURITY.md` (E18): the permission model covers both hosts, Recommended settings starts with the README's OpenCode rules and keeps the Claude Code block unchanged below, and the `allowed-tools` bullet says the installer copies none of those grants to OpenCode (`opencode/install.sh:235`); verify: `rg -n 'your Claude Code session already has' SECURITY.md` prints nothing

- [ ] 4.3 Check the security guide's read-only list against the source grants (E18) and `bash tests/guards.test.sh`

- [ ] 4.4 Correct approval and pre-commit descriptions and document issue creation under the plan grant (E18). Check against `lefthook.yml`, `skills/autopilot/scripts/run.sh` and the installed plan test.

## 5. Acceptance [user]
- [ ] 5.1 Rerun `bash opencode/install.sh` and, in an OpenCode session, take a small change to the approval question: the plan is readable in chat before you answer (E13)
- [ ] 5.2 Decide whether to update `AGENTS.md:2,4,6` yourself, including the guard suite's `jq` requirement, since this change leaves it alone (E19)
- [ ] 5.3 Optional compatibility check, only on a machine that already has Claude Code: `claude plugin validate --strict .`. Tick it as skipped otherwise (E22)

## 6. Check
- [ ] 6.1 `lefthook run pre-push --all-files` (E23: the repository's required check; it runs every test named in groups 1 to 3)
