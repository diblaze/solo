# routing-outcomes Specification

## Purpose

What solo in OpenCode keeps locally about how delegated work and reviews turned out, and what the user can read from it when deciding their route preferences.

## Requirements

### Requirement: Implementer attempts recorded
The system SHALL, in OpenCode, record one entry for each delegated implementer attempt, holding its level, label, selected model and variant, the models and variants that actually ran, its result (passed, failed, blocked or provider error), whether it followed a failed check or a provider error, and its elapsed time, with anything the session does not show left unknown.

#### Scenario: Attempt recorded
- **GIVEN** a finished implementer session on a hard group whose check passed
- **WHEN** the attempt is recorded
- **THEN** the entry holds the level, the agent's selected model and variant, the model and variant of the session's turns, "passed" and the elapsed seconds

#### Scenario: Retry and escalation marked
- **GIVEN** an attempt made after a provider error, and another made after a failed check
- **WHEN** each is recorded
- **THEN** each entry says which of the two it followed, and neither counts as a first attempt

#### Scenario: Unreadable session kept as unknown
- **GIVEN** a session that cannot be read completely, or has no turns
- **WHEN** the attempt is recorded
- **THEN** the entry keeps the result, with the actual model and elapsed time unknown

### Requirement: Completed reviews recorded
The system SHALL, in OpenCode, record each verified completed review once, holding the reviewer's models, elapsed time and reported finding counts by severity, and SHALL name an editor model only when exactly one known model edited the branch.

#### Scenario: Completed review recorded
- **GIVEN** a completed review reporting one CRIT and two WARN findings on a branch edited by one model
- **WHEN** it is verified
- **THEN** one entry holds the reviewer's model, those counts and that editor model, no level, and the verification output is unchanged

#### Scenario: Mixed editors not attributed
- **GIVEN** a branch edited by two models, or with an unattributed file
- **WHEN** its review is recorded
- **THEN** the entry says "mixed" or "unknown" and names no editor model

#### Scenario: Failed review not recorded
- **GIVEN** a reviewer session that yields "no review ran" or cannot be read
- **WHEN** it is verified
- **THEN** no review entry is written

### Requirement: Records hold no content
The system SHALL store no prompt, message text, code, path, repository or branch name, log or secret in a record.

#### Scenario: No content stored
- **GIVEN** a session whose turns hold text, tool input and file paths
- **WHEN** it is recorded
- **THEN** the stored entry holds none of them, and no readable session ID

### Requirement: Records stay local
The system SHALL keep records in one owner-readable file in the user's local state, outside every repository, and SHALL send them nowhere.

#### Scenario: Stored outside the repository
- **GIVEN** an attempt recorded from inside a repository
- **WHEN** the repository and the state directory are inspected
- **THEN** the working tree and Git directory hold no record, and only the owner can read the file

### Requirement: Recording never affects the work
The system SHALL leave picks, checks, reviews and gates as they are when recording fails or gets invalid input.

#### Scenario: Recording failure does not block
- **GIVEN** a state location that cannot be written
- **WHEN** an attempt is recorded or a review is verified
- **THEN** the command succeeds with the same result as before, with one warning

#### Scenario: Invalid input not recorded
- **GIVEN** an unknown level or result, or a session ID or label of the wrong form
- **WHEN** an attempt is recorded
- **THEN** nothing is written, the problem is named and the work goes on

### Requirement: Recording can be turned off and cleared
The system SHALL record nothing while the models file says `outcomes off`, and SHALL delete all records on request.

#### Scenario: Recording turned off
- **GIVEN** `outcomes off` in the models file
- **WHEN** an attempt or review is recorded
- **THEN** nothing is written and no session is read

#### Scenario: Records cleared
- **GIVEN** stored records
- **WHEN** the user clears them
- **THEN** none remain

### Requirement: Counts shown on request
The system SHALL show, only on request, plain counts, implementer attempts grouped by level, label, model and variant and reviews by reviewer model, variant and editor, keeping first attempts apart from retries and escalations and mixed or unknown attribution apart from single models, without percentages, ranking or route changes.

#### Scenario: Counts shown
- **GIVEN** records of two models with first attempts, a retry, an escalation and reviews with mixed editors
- **WHEN** the user asks for counts
- **THEN** each row shows how many entries it rests on, the retry and escalation stay out of the first-attempt counts, mixed reviews count for no single editor, and the models file is unchanged

#### Scenario: No records
- **GIVEN** no record file
- **WHEN** the user asks for counts
- **THEN** it says there are no records and succeeds

#### Scenario: Damaged record skipped
- **GIVEN** a record file with one unreadable line among valid ones
- **WHEN** the user asks for counts
- **THEN** the valid ones are counted and the number skipped is stated

### Requirement: Claude Code records no outcomes
The system SHALL record no outcomes in Claude Code.

#### Scenario: Claude Code records no outcome
- **GIVEN** a Claude Code session
- **WHEN** execute or review runs
- **THEN** its steps call for no outcome record
