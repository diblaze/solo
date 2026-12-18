## ADDED Requirements

### Requirement: Fix rounds capped
The system SHALL, before starting a fourth round of fixes on the same pull request's threads within one session, stop and ask the user whether to step back and reconsider the approach instead of fixing again.

#### Scenario: Fourth round asks first
- **GIVEN** a pull request whose threads went through three fix rounds in this session
- **WHEN** a reviewer leaves new unresolved threads
- **THEN** the comments skill asks the user to reconsider the approach before triaging them, and fixes only on the user's go-ahead
