## ADDED Requirements

### Requirement: Planner preference decides who plans
The system SHALL, in OpenCode, dispatch the planner that a configured model preference picks for the plan's level, instead of planning in the main session.

#### Scenario: Planner preference dispatched
- **GIVEN** an OpenCode session on Opus and a planner preference for the plan's level
- **WHEN** the plan is written
- **THEN** the preferred planner is dispatched once, and approval is asked as before

## MODIFIED Requirements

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
