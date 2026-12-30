# plan-gate Specification

## Purpose

The plan approval gate: how the approval question carries the plan summary so the user sees it while deciding, and when the plan is written in the main session instead of by the planner agent.

## Requirements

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

### Requirement: Ship asks no second approval
The system SHALL, when ship runs plan, take plan's approval question as ship's pause: on approve ship continues to execute without asking again, and on drop ship stops.

#### Scenario: Ship continues on plan's approval
- **GIVEN** ship running plan and the user approving at plan's question
- **WHEN** ship continues
- **THEN** no second approval question is asked and execute runs on the approved change

### Requirement: Rejected preview falls back to chat
The system SHALL, when the approval question is rejected for carrying a preview, print the summary in chat and ask again with the change path in the approve option's description.

#### Scenario: Preview rejected
- **GIVEN** a client that rejects an option preview
- **WHEN** plan asks for approval
- **THEN** the summary is printed in chat and the question is asked again with the change path in the approve option's description

### Requirement: Plan written where a fresh context pays
The system SHALL, when no planner preference applies, write the plan in the main session, to the planner's format and checked by the same validation, when the session runs on Opus or the change is small (three files or fewer by the request and no explorer needed), and SHALL dispatch the planner agent when the user approved Fable or the surface needs an explorer to find it. A session that cannot tell its model SHALL count as below Opus.

#### Scenario: Opus session plans inline
- **GIVEN** a session on Opus and a change whose surface needs no explorer
- **WHEN** the plan is written
- **THEN** no planner agent is dispatched and the change passes the same validation

#### Scenario: Small change planned inline
- **GIVEN** a session below Opus and a request naming two files
- **WHEN** the plan is written
- **THEN** no planner agent is dispatched

#### Scenario: Fable or big surface dispatched
- **GIVEN** the user approved Fable, or the surface needs an explorer to find it
- **WHEN** the plan is written
- **THEN** the planner agent is dispatched once, on Fable only after that yes

### Requirement: Planner preference decides who plans
The system SHALL, in OpenCode, dispatch the planner that a configured model preference picks for the plan's level, instead of planning in the main session.

#### Scenario: Planner preference dispatched
- **GIVEN** an OpenCode session on Opus and a planner preference for the plan's level
- **WHEN** the plan is written
- **THEN** the preferred planner is dispatched once, and approval is asked as before

### Requirement: Plan printed in chat without previews
The system SHALL, in OpenCode, print the change path in its own fenced block, the three-line summary, the requirement names per capability, the open questions and any PR split in chat before it asks for plan approval, also after a revise and when ship runs plan, and SHALL put the change path in the approve option's description. Under WSL it SHALL also print the change folder's Windows path in its own fenced block.

#### Scenario: Plan printed before the question in OpenCode
- **GIVEN** a written change that passes validation in an OpenCode session
- **WHEN** plan asks for approval, first or after a revise, also when ship runs it
- **THEN** the full summary is already in chat, the approve option's description holds the change path, and nothing is approved without the user's answer
