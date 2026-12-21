# cross-family-review Specification

## Purpose

How a review in OpenCode picks a reviewer from another model family than the session that wrote the code, what happens when that reviewer is not available, and how the session checks the other family's findings before fixing them.

## Requirements

### Requirement: Review runs on another model family
The system SHALL, in OpenCode, dispatch the reviewer copy of the other model family than the session's model (a GPT reviewer for a Claude session, a Claude reviewer for a GPT session), raised the same way as the default reviewer, unless the repository names its own reviewer, and SHALL change nothing when the session's family is unknown or the harness is Claude Code.

#### Scenario: Claude session gets a GPT reviewer
- **GIVEN** an OpenCode session on a Claude model and an installed GPT reviewer copy
- **WHEN** a review runs on a large diff
- **THEN** the raised GPT reviewer copy is dispatched

#### Scenario: GPT session gets a Claude reviewer
- **GIVEN** an OpenCode session on a GPT model and an installed Claude reviewer copy
- **WHEN** a review runs
- **THEN** the Claude reviewer copy is dispatched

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

### Requirement: Fallback when the other family is unavailable
The system SHALL fall back to the default reviewer when the other family's copy is not installed, or when it fails with a provider or model error and the default reviewer runs on another model, and SHALL report the model and family the review ran on, read from the reviewer's agent description, and whether an other-family review ran.

#### Scenario: Other-family reviewer unavailable
- **GIVEN** an OpenCode session whose other-family reviewer copy is not installed, or returns a provider or model error
- **WHEN** a review runs
- **THEN** the default reviewer is dispatched, and when it runs on the session's family the review report says no other-family review ran and why

#### Scenario: No distinct fallback
- **GIVEN** an other-family reviewer copy that fails with a provider or model error, and a default reviewer on the same model
- **WHEN** a review runs
- **THEN** the default reviewer is not tried, and the report says on its own line that no review ran and why

#### Scenario: Fallback reports its family
- **GIVEN** a GPT session with no Claude reviewer copy installed, and a default reviewer whose agent description names the Claude family
- **WHEN** a review runs
- **THEN** the default reviewer is dispatched and the report names its model and the Claude family

#### Scenario: Family read from the agent description
- **GIVEN** installed reviewer agents whose descriptions name their model and family
- **WHEN** a review picks or reports a reviewer
- **THEN** it takes the reviewer's family from that description, and a description naming no family counts as unknown

### Requirement: No review ran stops the gate
The system SHALL report "no review ran" with its reason on its own line when no reviewer completes, because the default reviewer also fails or runs on the failed copy's model, and execute and pr-ready SHALL then stop before committing or opening the pull request and ask the user.

#### Scenario: No review ran stops the gate
- **GIVEN** a review in which neither the other-family copy nor the default reviewer completes
- **WHEN** execute or pr-ready runs it
- **THEN** it stops before any commit or before the pull request opens, shows the "no review ran" line and asks the user how to go on

### Requirement: Other-family findings checked first
The system SHALL check every finding of a reviewer whose known family differs from the session's known family against the code before fixing it, whether that reviewer is a family copy or the default reviewer, and SHALL drop a finding that does not hold with a one-line reason in the review report.

#### Scenario: Finding that does not hold dropped
- **GIVEN** an other-family review with a finding the code at its `path:line` disproves
- **WHEN** the session works through the findings
- **THEN** that finding is not fixed and the report lists it as dropped with the reason

#### Scenario: Default reviewer of the other family checked
- **GIVEN** a GPT session in which the default reviewer, on a Claude model, ran the review
- **WHEN** the session works through the findings
- **THEN** it checks each finding against the code first, as after a family copy's review

### Requirement: Installer builds family copies
The system SHALL install, for each role that asks for family copies, one copy per model family (Claude and GPT) and its raised copy, on that family's model of the role's tier from the models file, else the role's own model when it is that family, else for Claude the newest catalog match; it SHALL skip with a message a family that has no model, a family copy on the role's own model, and a Claude catalog match that several providers or regions list.

#### Scenario: Family copies built
- **GIVEN** a models file that maps the GPT large tier, and a Claude large-tier model in the catalog
- **WHEN** the installer runs
- **THEN** the reviewer gets a GPT copy, a Claude copy and a raised copy of each, on those models

#### Scenario: Family without a model skipped
- **GIVEN** no GPT model in the models file
- **WHEN** the installer runs
- **THEN** no GPT reviewer copy is installed, the rest is, and the installer says the GPT copies were skipped

#### Scenario: Family copy same as the default skipped
- **GIVEN** a family whose model for the reviewer's tier is the default reviewer's model
- **WHEN** the installer runs
- **THEN** no copy for that family is installed, and the installer says it is the same model as the default reviewer

#### Scenario: Family pick at several providers skipped
- **GIVEN** no Claude line in the models file, a default reviewer on another family, and a catalog in which two providers list the Claude large tier
- **WHEN** the installer runs
- **THEN** it exits zero, installs no Claude copy, and prints the candidates and the models file line to add

#### Scenario: Family pick takes the named region
- **GIVEN** a GPT default reviewer, no `claude.opus` line, a catalog with `eu.claude-opus-4-8` and a newer `us.claude-opus-5` at one provider, and the region `eu` named
- **WHEN** the installer runs
- **THEN** the Claude reviewer copies use `eu.claude-opus-4-8`; with a region none of them has, they are skipped with the candidates and the `claude.opus` line to add

### Requirement: Agent description names its family
The system SHALL end each installed agent's description with its model and, when known, its family: the family whose family line in the models file names that model, else the family whose name the model ID contains with the provider stripped.

#### Scenario: Family named in the description
- **GIVEN** a models file that maps the large tier to an alias and names the same alias as the Claude large tier
- **WHEN** the installer runs
- **THEN** the default reviewer's description names that model and the Claude family, a GPT copy's names the GPT family, and with the Claude line removed the default reviewer's description names its model and no family
