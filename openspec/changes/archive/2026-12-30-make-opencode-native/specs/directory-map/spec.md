## MODIFIED Requirements
### Requirement: Unloaded maps are reported
In Claude Code, the system SHALL report that nested map files load only when `instructionFiles` is `claude-md-and-agents-md` if the repository has a root `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md`. It SHALL NOT change their content or the setting, and SHALL delete those files only on the user's yes. In OpenCode it SHALL leave those files alone and name each `CLAUDE.md` whose automatic loading a new `AGENTS.md` would prevent, both at approval and in the report.

#### Scenario: Repo with CLAUDE.md warned
- **GIVEN** a repository with a root `CLAUDE.md`
- **WHEN** the map is written in Claude Code
- **THEN** the report names the `instructionFiles` option and asks whether to delete the `CLAUDE.md` so the nested files load; nothing is deleted or changed without a yes

#### Scenario: OpenCode map warns before replacing fallback instructions
- **GIVEN** a root or mapped subdirectory with `CLAUDE.md` and no `AGENTS.md`
- **WHEN** OpenCode proposes and writes the new map
- **THEN** the approval question and final report identify the affected `CLAUDE.md` and explain the precedence change, without editing it or proposing deletion
