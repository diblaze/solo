## ADDED Requirements

### Requirement: Publish the approved revision
The helper SHALL require approved base and head commit IDs for writes, compare them against the fetched publication base and local head before writing, and push only the approved commit. Dry runs MAY omit the IDs.

#### Scenario: Publication range changed
- **GIVEN** approval for a verified range
- **WHEN** the fetched base or the local head has changed
- **THEN** the helper refuses before pushing or changing the pull request

### Requirement: Publish to one identified repository
The helper SHALL require a single push URL for `origin` and compare the live base in the target repository with the fetched base before writing. It SHALL select an existing pull request only when its head repository matches the push destination. For a user fork it SHALL explicitly name the fork owner when opening a pull request.

#### Scenario: Fetch and push repositories differ
- **GIVEN** `origin` fetches from a fork and pushes to the pull request's target repository
- **WHEN** the approved fetched base differs from the target's live base
- **THEN** the helper refuses before any label change, push or pull request write

#### Scenario: Another fork owns the same branch name
- **GIVEN** a user fork and an unrelated pull request from a different fork with the same branch name
- **WHEN** the approved base matches both the fork and its upstream
- **THEN** the helper opens the pull request from the user's fork and leaves the unrelated pull request unchanged

#### Scenario: Multiple push destinations
- **GIVEN** two push URLs configured for `origin`
- **WHEN** the helper checks the destination
- **THEN** it refuses before a push or forge write
