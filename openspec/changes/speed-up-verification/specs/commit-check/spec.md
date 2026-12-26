## ADDED Requirements

### Requirement: Verification belongs to one commit range
The system SHALL check the range resolved at launch and return success only if both endpoints still resolve to those commits at completion.

#### Scenario: Range remains current
- **GIVEN** unchanged base and tip commits
- **WHEN** verification succeeds twice
- **THEN** both runs check every commit oldest first, even with identical trees

#### Scenario: Range becomes stale
- **GIVEN** a check passes for each original commit
- **WHEN** the base or tip moves or disappears during the run
- **THEN** verification exits nonzero, identifies the stale range and removes its temporary worktree

#### Scenario: Invalid starting point
- **GIVEN** a base that cannot resolve to a commit
- **WHEN** verification starts
- **THEN** it fails before running any check
