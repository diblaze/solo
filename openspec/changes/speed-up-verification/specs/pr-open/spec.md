## ADDED Requirements

### Requirement: Publish the approved revision
The helper SHALL require approved base and head commit IDs for writes, compare them against the fetched publication base and local head before writing, and push only the approved commit. Dry runs MAY omit the IDs.

#### Scenario: Publication range changed
- **GIVEN** approval for a verified range
- **WHEN** the fetched base or the local head has changed
- **THEN** the helper refuses before pushing or changing the pull request
