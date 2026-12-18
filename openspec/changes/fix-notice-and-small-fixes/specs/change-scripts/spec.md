## ADDED Requirements

### Requirement: Too-old shell refused by change scripts
The system SHALL exit 127 with a message naming Bash 4.4, after the search tool check and before reading the change or any ref, when the shell running a change script lacks the array features the scripts use.

#### Scenario: Change script on an old shell refused
- **GIVEN** a shell in which `mapfile` is not available
- **WHEN** any change script runs
- **THEN** it exits 127 and stderr names Bash 4.4
