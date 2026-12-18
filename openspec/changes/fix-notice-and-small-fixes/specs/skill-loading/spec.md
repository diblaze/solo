## MODIFIED Requirements

### Requirement: Only read-only calls are pre-approved
The system SHALL run a skill's read-only script calls and its load-time reads without a permission prompt, and SHALL keep the prompt for every script that writes local state, writes to the forge, or runs a caller-supplied command.

#### Scenario: Read-only script runs without a prompt
- **GIVEN** default permission settings
- **WHEN** a skill validates a change, reads an issue, lists issues or milestones, checks the directory map, or scans its changes for placeholders, using the command its step names
- **THEN** the call runs without a permission prompt

#### Scenario: State-changing script still asks
- **GIVEN** default permission settings
- **WHEN** a skill creates a change, sets a change's status, creates the tracking issue, writes an issue or milestone, checks every commit with a supplied command, folds specs, opens a PR or merges one
- **THEN** Claude Code asks before the call runs, including an issue write whose command starts like a pre-approved issue list, and no skill pre-approves anything beyond its listed read-only calls, in any frontmatter form
