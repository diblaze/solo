# review-discipline Specification

## Purpose

What the read-only reviewer agent probes in a diff beyond callers and slop, how each finding names the same bug class elsewhere, and what it must check before a suspicion becomes a finding.

## Requirements

### Requirement: Reviewer probes parsing, illegal states and reruns
The system SHALL have the reviewer flag outside data that is parsed or re-checked past the point where it enters, a runtime check that guards a state the types could make impossible, and an operation that ends in a different state when run twice or rerun after a crash halfway.

#### Scenario: Rerun probe in the procedure
- **GIVEN** the reviewer agent's procedure
- **WHEN** it reviews a diff
- **THEN** its break-it step names parsing once at the entry point, illegal states the types could rule out, and running twice or after a crash halfway

### Requirement: Finding names its bug class elsewhere
The system SHALL have the reviewer grep the repository for each finding's bug class and list every other site on the finding's `Also at:` line, so the class is fixed in one round.

#### Scenario: Same bug elsewhere listed
- **GIVEN** a finding whose missing check also appears in two other files
- **WHEN** the reviewer reports it
- **THEN** the finding line ends with `Also at:` and both other `path:line` sites

### Requirement: Finding checked before it is reported
The system SHALL have the reviewer report a behavioral claim only after checking that no guard outside the hunk prevents it, that the framework or language does not already handle it, and that a concrete input makes it fail. A cut, missing-test or spec-coverage finding SHALL instead carry concrete proof of the redundancy or omission. A suspicion that fails its check SHALL go under open questions, not the findings.

#### Scenario: Unchecked suspicion becomes an open question
- **GIVEN** a suspected bug for which the reviewer cannot name a failing input
- **WHEN** it reports
- **THEN** the suspicion appears under `Open questions:` with what would settle it, and not as a CRIT, WARN or CUT line

#### Scenario: Cut and coverage findings need proof, not a failing input
- **GIVEN** a helper no caller uses, and a scenario that no test in the diff exercises
- **WHEN** the reviewer reports
- **THEN** both are findings, a CUT naming the empty caller grep and a WARN naming the untested scenario, with no failing input asked of either
