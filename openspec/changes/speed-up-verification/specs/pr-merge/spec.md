## ADDED Requirements

### Requirement: Merge the approved revision
The helper SHALL require approved base and head commit IDs for writes, check the live base and pull request head before writing and send the approved head as a merge precondition. Dry runs MAY omit the IDs.

#### Scenario: Merge range changed
- **GIVEN** approval for a verified pull request
- **WHEN** either commit differs at the preflight check
- **THEN** the helper refuses before changing settings, merging or deleting branches

#### Scenario: Head replaced after preflight
- **GIVEN** a successful preflight
- **WHEN** the pull request head changes before the merge
- **THEN** the merge request requires the earlier approved head and the helper stops on refusal
