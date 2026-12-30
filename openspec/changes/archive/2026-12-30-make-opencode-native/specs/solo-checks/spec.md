## ADDED Requirements
### Requirement: Checks need no Claude Code
The system SHALL run its local hooks and CI without running or downloading Claude Code, and SHALL fail the repository check when a hook, a workflow or the suite runner names its command or package.

#### Scenario: Claude Code in hooks or CI refused
- **GIVEN** a hook, workflow or suite runner that runs the Claude Code command or downloads its package
- **WHEN** the repository check runs
- **THEN** it fails and names the file and line

### Requirement: Plugin files checked offline
The system SHALL fail the repository check, without network access, when a plugin manifest is not valid JSON, lacks a required field, holds a field solo does not use, or disagrees with the marketplace entry, and when a skill or agent header does not carry its own name and a one-line description that every host can parse.

#### Scenario: Broken plugin manifest refused
- **GIVEN** a plugin or marketplace manifest with invalid JSON, a missing name, version, description, author or owner, an unknown top-level field, or a marketplace entry with another plugin name or source
- **WHEN** the repository check runs
- **THEN** it fails and names the manifest

#### Scenario: Broken skill or agent header refused
- **GIVEN** a skill or agent file without a closed header, with a name other than its folder or file name, or with a missing description or one that breaks an unquoted YAML value
- **WHEN** the repository check runs
- **THEN** it fails and names the file
