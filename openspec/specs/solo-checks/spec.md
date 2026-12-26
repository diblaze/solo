# solo-checks Specification

## Purpose

Run Solo's offline test suites faster without changing what a passing check covers.

## Requirements

### Requirement: Bounded suite execution
The system SHALL run the same offline suites exactly once on success in local hooks and CI, overlapping at most two independent suites by default or one at a time in serial mode.

#### Scenario: Same coverage in both modes
- **GIVEN** all suites pass
- **WHEN** the default and serial checks run
- **THEN** both finish the same suite list once, with peak concurrency two and one respectively

#### Scenario: Unsupported mode
- **GIVEN** an unrecognized argument
- **WHEN** the suite check starts
- **THEN** it exits nonzero before launching any suite

### Requirement: Failed batches block progress
The system SHALL collect all started suite results and stop before the next batch on any failure.

#### Scenario: A suite fails
- **GIVEN** one or both peers fail, including a missing command, or a serial suite fails
- **WHEN** the batch finishes
- **THEN** the check exits nonzero with the failing suite names and diagnostics and no later batch runs

#### Scenario: Interrupted batch
- **GIVEN** two running suites
- **WHEN** the runner receives a termination request
- **THEN** it launches nothing further, settles both jobs and exits nonzero
