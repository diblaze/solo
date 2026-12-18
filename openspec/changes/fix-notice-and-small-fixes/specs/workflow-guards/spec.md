## ADDED Requirements

### Requirement: Commit guard names a too-old shell
The system SHALL exit 127, a non-blocking hook error, with a message naming Bash 4.4, when the shell running the commit guard lacks the array features it uses.

#### Scenario: Commit guard on an old shell
- **GIVEN** a shell in which `mapfile` is not available
- **WHEN** the commit guard reads a commit event
- **THEN** it exits 127 and stderr names Bash 4.4
