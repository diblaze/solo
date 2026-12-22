## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: Fallback when the other family is unavailable
The system SHALL fall back to the default reviewer when the other family's copy is not installed, or when it fails with a provider or model error and the default reviewer runs on another model, and SHALL report the model and family the review ran on and whether an other-family review ran. The family SHALL be read from the agent description when picking and from the reviewer's session when reporting.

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

## REMOVED Requirements

### Requirement: Review runs on another model family
**Reason**: It picks by the session's model, which is not always the model that edited.
**Migration**: Replaced by "Review runs on a family that did not edit".
