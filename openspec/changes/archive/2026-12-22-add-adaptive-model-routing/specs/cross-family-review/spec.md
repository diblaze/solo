## MODIFIED Requirements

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
