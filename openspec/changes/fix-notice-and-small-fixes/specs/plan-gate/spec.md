## Purpose
The plan approval gate: how the approval question carries the plan summary so the user sees it while deciding, and when the plan is written in the main session instead of by the planner agent.

## ADDED Requirements

### Requirement: Plan summary rides in the approval question
The system SHALL ask for plan approval with a one-line question whose approve option carries, as its preview, the change path in its own fenced block, the three-line summary, the requirement names per capability, the open questions and any PR split. Under WSL the preview SHALL also carry the change folder's Windows path in its own fenced block.

#### Scenario: Summary shown in the approval dialog
- **GIVEN** a written change that passes validation
- **WHEN** plan or ship asks for approval
- **THEN** the question is one line and the approve option's preview holds the change path in a fenced block, the summary, the requirement names and the open questions

#### Scenario: Windows path shown under WSL
- **GIVEN** a session where `WSL_DISTRO_NAME` is `Ubuntu` and the change folder is `/srv/r/openspec/changes/add-x`
- **WHEN** plan asks for approval
- **THEN** the preview also holds `\\wsl$\Ubuntu\srv\r\openspec\changes\add-x` in its own fenced block

### Requirement: Rejected preview falls back to chat
The system SHALL, when the approval question is rejected for carrying a preview, print the summary in chat and ask again with the change path in the approve option's description.

#### Scenario: Preview rejected
- **GIVEN** a client that rejects an option preview
- **WHEN** plan asks for approval
- **THEN** the summary is printed in chat and the question is asked again with the change path in the approve option's description

### Requirement: Plan written where a fresh context pays
The system SHALL write the plan in the main session, to the planner's format and checked by the same validation, when the session runs on Opus or the change is small (three files or fewer by the request and no explorer needed), and SHALL dispatch the planner agent when the user approved Fable or the surface needs an explorer to find it. A session that cannot tell its model SHALL count as below Opus.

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
