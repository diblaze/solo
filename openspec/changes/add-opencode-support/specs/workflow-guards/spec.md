## ADDED Requirements

### Requirement: Commit guard runs in OpenCode
The system SHALL apply the same commit guard to every shell command an OpenCode agent runs, refusing a commit on main or master that carries an approved change folder with code and telling the agent to branch first, and SHALL let the command run unchanged in every other case, including when the guard cannot run.

#### Scenario: Change commit on main refused in OpenCode
- **GIVEN** an OpenCode session in a repository on main whose approved change folder and code are staged
- **WHEN** the agent runs a commit through the shell tool
- **THEN** the commit does not run and the agent sees the guard's message to branch first

#### Scenario: Other commands pass in OpenCode
- **GIVEN** an OpenCode session in a repository on main with an approved change folder staged
- **WHEN** the agent runs a shell command that is not a commit, or commits on another branch
- **THEN** the command runs as written

#### Scenario: OpenCode guard fault lets the command run
- **GIVEN** an OpenCode session where the guard script is missing or fails to start
- **WHEN** the agent runs a commit
- **THEN** the command runs as written
