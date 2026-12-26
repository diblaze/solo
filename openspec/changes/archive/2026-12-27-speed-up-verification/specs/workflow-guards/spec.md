## ADDED Requirements

### Requirement: Background checks block dependent work
The system SHALL overlap an isolated long check only with independent read-only preparation and require its actual successful completion before advancing.

#### Scenario: Report prepared while checking
- **GIVEN** the host can report completion of an isolated check
- **WHEN** the main session starts it in the background
- **THEN** it may prepare a summary but cannot edit, mark work complete or publish until the result is confirmed

#### Scenario: No reliable background completion
- **GIVEN** isolation or completion tracking is unavailable
- **WHEN** a required check is due
- **THEN** it runs in the foreground

#### Scenario: No current success
- **GIVEN** a pending, lost, cancelled, failed or stale run
- **WHEN** the session reaches a dependent step
- **THEN** it stops there until a current run succeeds

### Requirement: Final verification covers the proposed revision
The system SHALL require current evidence for every required check on the final revision before requesting publication or merge, including required remote checks before merge.

#### Scenario: History changes after verification
- **GIVEN** a rewrite, fold, rebase or changed base after earlier checks
- **WHEN** a push or lease push is proposed
- **THEN** the final range is verified before asking for that push and earlier approval does not carry over

#### Scenario: Merge evidence incomplete
- **GIVEN** missing or unsuccessful required results or a different pull request head or base
- **WHEN** merge is requested
- **THEN** the session withholds the merge question until verification is current and complete

#### Scenario: Separate decisions on verified work
- **GIVEN** the required checks pass for the current revision
- **WHEN** the session presents results and the pending writes together
- **THEN** push and open require one explicit decision, merge a separate decision and each subsequent lease push its own decision
