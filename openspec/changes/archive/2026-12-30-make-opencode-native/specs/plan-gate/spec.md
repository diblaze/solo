## ADDED Requirements
### Requirement: Plan printed in chat without previews
The system SHALL, in OpenCode, print the change path in its own fenced block, the three-line summary, the requirement names per capability, the open questions and any PR split in chat before it asks for plan approval, also after a revise and when ship runs plan, and SHALL put the change path in the approve option's description. Under WSL it SHALL also print the change folder's Windows path in its own fenced block.

#### Scenario: Plan printed before the question in OpenCode
- **GIVEN** a written change that passes validation in an OpenCode session
- **WHEN** plan asks for approval, first or after a revise, also when ship runs it
- **THEN** the full summary is already in chat, the approve option's description holds the change path, and nothing is approved without the user's answer

## MODIFIED Requirements
### Requirement: Plan summary rides in the approval question
The system SHALL ask for plan approval with a one-line question. Where the question tool offers option previews, the approve option SHALL carry, as its preview, the change path in its own fenced block, the three-line summary, the requirement names per capability, the open questions and any PR split. Under WSL the preview SHALL also carry the change folder's Windows path in its own fenced block.

#### Scenario: Summary shown in the approval dialog
- **GIVEN** a written change that passes validation, in a session whose question tool offers option previews
- **WHEN** plan asks for approval, also when ship runs it
- **THEN** the question is one line and the approve option's preview holds the change path in a fenced block, the summary, the requirement names and the open questions

#### Scenario: Windows path shown under WSL
- **GIVEN** such a session where `WSL_DISTRO_NAME` is `Ubuntu` and the change folder is `/srv/r/openspec/changes/add-x`
- **WHEN** plan asks for approval
- **THEN** the preview also holds `\\wsl$\Ubuntu\srv\r\openspec\changes\add-x` in its own fenced block

### Requirement: Revise amends and asks again
The system SHALL, when the user picks revise at plan approval (also when ship runs plan), amend the change with the user's changes, run the same validation until it passes, and ask for approval again in the same format.

#### Scenario: Revise amends and asks again
- **GIVEN** a plan approval question and the user picking revise with a change to one task
- **WHEN** plan handles the answer
- **THEN** the change is amended, validation passes, and the approval question is asked again with the updated summary in chat for OpenCode or a fresh preview where supported
