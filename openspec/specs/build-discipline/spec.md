# build-discipline Specification

## Purpose

The stop rules that keep investigate, tdd and refactor honest: when a repeated fix must test its premise, what a test may assert and where green may come from, and when a refactoring step is reverted or stopped.

## Requirements

### Requirement: Shared premise tested after two failed fixes
The system SHALL, when two fixes resting on the same premise have failed the same check, write that premise as one sentence and test it before planning a third fix.

#### Scenario: Third fix on an untested premise refused
- **GIVEN** an investigation where two earlier fixes on one premise failed the same check
- **WHEN** a fix plan is due
- **THEN** the premise is stated in one sentence and tested first

### Requirement: Bug-fix test asserts the correct behavior
The system SHALL have a test for a bug fix assert the correct result, not the error or wrong value the bug produces, unless raising is the specified behavior; such a test that passes before the fix SHALL be rewritten. A red failure SHALL come from the code under test, the bug's own exception included, not from an import error, typo or harness problem.

#### Scenario: Bug-fix test asserts the fix
- **GIVEN** a fix for a function that throws on an empty list where it should return zero
- **WHEN** the red test is written
- **THEN** it asserts the zero result and fails before the fix, the thrown exception counting as that red failure

### Requirement: Green stays inside the change's scope
The system SHALL refuse a green step that edits code outside the approved scope, such as a shared library or another package outside it, and SHALL instead redesign the test or defer the behavior.

#### Scenario: Out-of-scope green refused
- **GIVEN** a red test whose quickest green edits a shared library outside the change
- **WHEN** the green step is chosen
- **THEN** the library is not edited, and the test is redesigned or the behavior deferred

### Requirement: Hollow and first-run-green tests stopped
The system SHALL throw out a test that would still pass if every function returned nothing, unless doing nothing is the specified behavior, and SHALL stop the loop to diagnose a new test that passes on its first run.

#### Scenario: No-op test thrown out
- **GIVEN** a test that only checks the call does not throw
- **WHEN** it is reviewed in the red step
- **THEN** it is replaced by one that asserts what the code does

#### Scenario: First-run pass diagnosed
- **GIVEN** a new test that passes the first time it runs
- **WHEN** the red step checks the run
- **THEN** the loop stops and names why it passed before any code is written

### Requirement: Red refactor step reverted
The system SHALL revert a refactoring move whose test run is red to the last green state, never patch forward, SHALL leave bugs found mid-refactor for the report, and SHALL stop and re-scope with the user when edits spread past the named target.

#### Scenario: Red move reverted
- **GIVEN** a refactoring move after which a test fails
- **WHEN** the next step is chosen
- **THEN** the move is reverted and no fix is layered on top

#### Scenario: Spreading edits stop the refactor
- **GIVEN** a move that would need edits in files outside the named target
- **WHEN** it is planned
- **THEN** the refactor stops, the spread is reported, and the user re-scopes
