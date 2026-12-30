# solo-checks Specification

## Purpose

Run Solo's offline test suites faster without changing what a passing check covers.

## Requirements

### Requirement: Bounded suite execution
The system SHALL run the same offline suites exactly once on success in local hooks and CI, overlapping at most two independent suites by default or one at a time in serial mode.

#### Scenario: Same coverage in both modes
- **GIVEN** all suites pass
- **WHEN** the default and serial checks run
- **THEN** both finish the same suite list once, with peak concurrency two and one respectively

#### Scenario: Unsupported mode
- **GIVEN** an unrecognized argument
- **WHEN** the suite check starts
- **THEN** it exits nonzero before launching any suite

### Requirement: Failed batches block progress
The system SHALL collect all started suite results and stop before the next batch on any failure.

#### Scenario: A suite fails
- **GIVEN** one or both peers fail, including a missing command, or a serial suite fails
- **WHEN** the batch finishes
- **THEN** the check exits nonzero with the failing suite names and diagnostics and no later batch runs

#### Scenario: Interrupted batch
- **GIVEN** two running suites
- **WHEN** the runner receives a termination request
- **THEN** it launches nothing further, settles both jobs and exits nonzero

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
