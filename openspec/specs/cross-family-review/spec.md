# cross-family-review Specification

## Purpose

How a review in OpenCode picks a reviewer from another model family than the session that wrote the code, what happens when that reviewer is not available, and how the session checks the other family's findings before fixing them.

## Requirements

### Requirement: Fallback when the other family is unavailable
The system SHALL try the other family's reviewer preferences in order, then its family copy, then the default reviewer, passing over one that is not installed and, after a provider or model error, every reviewer on a model that failed, and SHALL report the model and family the review ran on and whether an other-family review ran. The family SHALL be read from the agent description when picking and from the reviewer's session when reporting.

#### Scenario: Failed reviewer preferences tried in order
- **GIVEN** GPT-only edits, two Claude reviewer preferences on different models, and a default reviewer on a third model
- **WHEN** the first fails with a provider error, and then the second does
- **THEN** the second is picked after the first, the default reviewer after both, and no failed model is tried again

#### Scenario: Other-family reviewer unavailable
- **GIVEN** an OpenCode session whose other-family reviewer copy is not installed, or returns a provider or model error
- **WHEN** a review runs
- **THEN** the default reviewer is picked, and when it runs on an editor's family the user is asked first and the review report says no other-family review ran and why

#### Scenario: No distinct fallback
- **GIVEN** an other-family reviewer copy that fails with a provider or model error, and a default reviewer on the same model
- **WHEN** a review runs
- **THEN** the default reviewer is not tried, and the report says on its own line that no review ran and why

#### Scenario: Fallback reports its family
- **GIVEN** GPT-only edits with no Claude reviewer copy installed, and a default reviewer that runs on a Claude model
- **WHEN** a review runs
- **THEN** the default reviewer is dispatched and the report names its model and the Claude family

#### Scenario: Family read from the agent description
- **GIVEN** installed reviewer agents whose descriptions name their model and family
- **WHEN** a review picks a reviewer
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

### Requirement: Review runs on a family that did not edit
The system SHALL, in OpenCode, dispatch the reviewer copy of the model family that made none of the recorded edits, raised the same way as the default reviewer, unless the repository names its own reviewer, and SHALL change nothing in Claude Code.

#### Scenario: GPT edits get a Claude reviewer
- **GIVEN** a Claude session whose branch was edited only by a GPT implementer, and an installed Claude reviewer copy
- **WHEN** a review runs
- **THEN** the Claude reviewer copy is dispatched

#### Scenario: Claude edits get a GPT reviewer
- **GIVEN** a GPT session whose branch was edited only on Claude models, and an installed GPT reviewer copy
- **WHEN** a review runs on a large diff
- **THEN** the raised GPT reviewer copy is dispatched

#### Scenario: Aliased editor model classified
- **GIVEN** an editing model whose ID names no family and a models file line that names it as a family's model
- **WHEN** a review picks its reviewer
- **THEN** the editor counts as that family

#### Scenario: Claude Code keeps its reviewer
- **GIVEN** a Claude Code session
- **WHEN** a review runs
- **THEN** the plugin's reviewer is dispatched as before

#### Scenario: Named reviewer not swapped
- **GIVEN** an OpenCode session and instructions that name a reviewer for the repository
- **WHEN** a review runs
- **THEN** the named reviewer is dispatched, not a family copy, and its independence is checked like any other reviewer's

### Requirement: Review without independence needs approval
The system SHALL ask the user before dispatching a reviewer when both families or an unknown model edited, or when the picked reviewer shares an editor's family, SHALL state the editors and the overlap in the question and the report, and SHALL let execute and pr-ready go on after a review that is not independent only with that approval.

#### Scenario: Mixed editors disclosed
- **GIVEN** a branch edited by both a GPT and a Claude model
- **WHEN** a review runs
- **THEN** both families' reviewers are selected, both editors and the overlap are shown, and nothing is dispatched before the user approves; each result is verified and any missing family disclosed

#### Scenario: Unknown editor asks first
- **GIVEN** a branch with an edit by an unknown model or with no evidence
- **WHEN** a review runs
- **THEN** the user is told which files are unattributed and asked before a reviewer is dispatched

#### Scenario: Unapproved overlap stops the gate
- **GIVEN** a review that is not independent and that the user did not approve
- **WHEN** execute or pr-ready runs it
- **THEN** it stops before any commit or before the pull request opens and shows why

### Requirement: Review verified from the reviewer's session
The system SHALL, in OpenCode, read the finished reviewer's models, agent, parent, outcome and final findings from its session, and SHALL call the review independent only when the expected agent ran as a child of the reviewing session, it succeeded, it returned findings or an explicit empty result, and every model it ran on has a known family that no editor shares.

#### Scenario: Independent review verified
- **GIVEN** GPT-only edits and a Claude reviewer child that succeeded and returned findings
- **WHEN** the review is verified
- **THEN** it is reported as independent with the model the reviewer ran on

#### Scenario: Reviewer ran on another model than its agent names
- **GIVEN** GPT-only edits and a reviewer whose agent names a Claude model but whose turns ran on a GPT model
- **WHEN** the review is verified
- **THEN** it is reported as not independent, naming the shared family

#### Scenario: Failed or empty review not counted
- **GIVEN** a reviewer child that did not succeed, or succeeded without findings or an explicit empty result
- **WHEN** the review is verified
- **THEN** it is reported as "no review ran" with the reason

#### Scenario: Unverifiable reviewer not counted as independent
- **GIVEN** a reviewer session that cannot be read, or that is not a child of the reviewing session
- **WHEN** the review is verified
- **THEN** it is reported as not independent with the reason
