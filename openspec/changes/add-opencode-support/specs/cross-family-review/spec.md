## Purpose
How a review in OpenCode picks a reviewer from another model family than the session that wrote the code, what happens when that reviewer is not available, and how the session checks the other family's findings before fixing them.

## ADDED Requirements

### Requirement: Review runs on another model family
The system SHALL, in OpenCode, dispatch the reviewer copy of the other model family than the session's model (a GPT reviewer for a Claude session, a Claude reviewer for a GPT session), raised the same way as the default reviewer, unless the repository names its own reviewer; it SHALL fall back to the default reviewer and say so when that copy is not installed or fails with a provider or model error, and SHALL change nothing when the session's family is unknown or the harness is Claude Code.

#### Scenario: Claude session gets a GPT reviewer
- **GIVEN** an OpenCode session on a Claude model and an installed GPT reviewer copy
- **WHEN** a review runs on a large diff
- **THEN** the raised GPT reviewer copy is dispatched

#### Scenario: GPT session gets a Claude reviewer
- **GIVEN** an OpenCode session on a GPT model and an installed Claude reviewer copy
- **WHEN** a review runs
- **THEN** the Claude reviewer copy is dispatched

#### Scenario: Other-family reviewer unavailable
- **GIVEN** an OpenCode session whose other-family reviewer copy is not installed, or returns a provider or model error
- **WHEN** a review runs
- **THEN** the default reviewer is dispatched and the review report says the review stayed in the session's family and why

#### Scenario: Unknown session family unchanged
- **GIVEN** an OpenCode session whose model ID names neither family, or no model ID
- **WHEN** a review runs
- **THEN** the default reviewer is dispatched

#### Scenario: Claude Code keeps its reviewer
- **GIVEN** a Claude Code session
- **WHEN** a review runs
- **THEN** the plugin's reviewer is dispatched as before

#### Scenario: Named reviewer not swapped
- **GIVEN** an OpenCode session and instructions that name a reviewer for the repository
- **WHEN** a review runs
- **THEN** the named reviewer is dispatched, not a family copy

### Requirement: Other-family findings checked first
The system SHALL check every finding of a reviewer that ran on another family than the session against the code before fixing it, and SHALL drop a finding that does not hold with a one-line reason in the review report.

#### Scenario: Finding that does not hold dropped
- **GIVEN** an other-family review with a finding the code at its `path:line` disproves
- **WHEN** the session works through the findings
- **THEN** that finding is not fixed and the report lists it as dropped with the reason

### Requirement: Installer builds family copies
The system SHALL install, for each role that asks for family copies, one copy per model family (Claude and GPT) and its raised copy, on that family's model of the role's tier from the models file, else the role's own model when it is that family, else for Claude the newest catalog match; it SHALL skip with a message a family that has no model.

#### Scenario: Family copies built
- **GIVEN** a models file that maps the GPT large tier, and a Claude large-tier model in the catalog
- **WHEN** the installer runs
- **THEN** the reviewer gets a GPT copy, a Claude copy and a raised copy of each, on those models

#### Scenario: Family without a model skipped
- **GIVEN** no GPT model in the models file
- **WHEN** the installer runs
- **THEN** no GPT reviewer copy is installed, the rest is, and the installer says the GPT copies were skipped
