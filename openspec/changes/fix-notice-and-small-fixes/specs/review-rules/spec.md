## ADDED Requirements

### Requirement: Too-old shell refused by name
The system SHALL exit 127, before reading any ref or printing any rules, with a message naming Bash 4.4, when the shell running it lacks the array features the rules lookup needs.

#### Scenario: Shell without the array builtins refused
- **GIVEN** a shell in which `mapfile` is not available
- **WHEN** rules are requested
- **THEN** it exits 127, stderr names Bash 4.4, and no rules are printed
