# model-routing Specification

## Purpose

How solo in OpenCode picks the agent, and so the model and effort, for each exploration, plan, task group and review from the user's own preferences, and what happens when that pick is declined, unavailable or not good enough.

## Requirements

### Requirement: Agent picked from the user's preferences
The system SHALL, in OpenCode, pick the first eligible agent from the user's ordered preferences for the role and the level of the work (light, normal, hard or heavy), and SHALL give the same answer for the same preferences, installed agents and input.

#### Scenario: First preference picked
- **GIVEN** a GPT and then a Claude preference for hard implementer work, and the reverse order for hard planning
- **WHEN** an agent is picked for each
- **THEN** the implementer runs on the GPT model and the planner on the Claude model, each with its configured variant

#### Scenario: Preference without an agent skipped
- **GIVEN** a first preference whose agent the installer has not built, and a second one that is installed
- **WHEN** an agent is picked
- **THEN** the second is picked and the first is named as skipped because it is not installed

#### Scenario: Malformed preference refused at pick
- **GIVEN** a preference line with an unknown role, or without a variant
- **WHEN** an agent is picked
- **THEN** the pick fails naming that line, and picks nothing

### Requirement: Task label goes before the level
The system SHALL let the user name preferences for a label of their own, and SHALL try a matching label's preferences before those of the level.

#### Scenario: Label preferred over level
- **GIVEN** a preference for implementer work labelled `ui` and another for normal implementer work
- **WHEN** a normal task group is picked with the label `ui`, and another without a label
- **THEN** the first gets the `ui` preference and the second the normal one

### Requirement: No preference changes nothing
The system SHALL keep the existing choice of agent when no preference matches the role and context, and SHALL never route in Claude Code.

#### Scenario: No route keeps the usual agent
- **GIVEN** a models file without a preference for the role and level
- **WHEN** an agent is picked
- **THEN** no agent is returned, with the reason, and the skill's existing rule applies

#### Scenario: Claude Code does not route
- **GIVEN** a Claude Code session
- **WHEN** a skill dispatches a role
- **THEN** its steps call for no routing

### Requirement: Every dispatching skill routes
The system SHALL route in every skill that dispatches an explorer, planner or implementer, once per dispatch and so per task group.

#### Scenario: Dispatching skills route
- **GIVEN** the skills that dispatch an explorer, planner or implementer
- **WHEN** one of them dispatches in OpenCode
- **THEN** its steps pick the agent from the preferences first

### Requirement: Choice explained
The system SHALL show, before each routed dispatch, the agent, its model and a one-line reason naming the context, the preference's position and anything skipped, and SHALL report the models that actually edited each group.

#### Scenario: Pick carries its reason
- **GIVEN** a pick that took the second of three preferences after the first was skipped
- **WHEN** it is returned
- **THEN** it holds the agent, model, family, and a one-line reason with the context, position and skipped model

#### Scenario: Actual model reported
- **GIVEN** a routed task group whose recorded editor differs from the picked model
- **WHEN** execute reports
- **THEN** the report names both, and the recorded editor is the one that counts for the review

### Requirement: Consent before a guarded model
The system SHALL ask the user before dispatching any role on a Fable model, on the largest tier's model or on a preference the user marked to ask, and SHALL go to the next preference when the answer is no.

#### Scenario: Fable preference asks first
- **GIVEN** a preference for a Fable model, or for the model the largest tier is mapped to
- **WHEN** it is picked, also through an escalation or a family override
- **THEN** the pick says the user must be asked, and nothing is dispatched before the yes

#### Scenario: Marked preference asks first
- **GIVEN** a preference marked to ask on a model that is not guarded otherwise
- **WHEN** it is picked
- **THEN** the pick says the user must be asked

#### Scenario: Declined preference skipped
- **GIVEN** a picked preference the user declined
- **WHEN** the next agent is picked
- **THEN** no agent on the declined model is returned

### Requirement: User override wins
The system SHALL use the family, model or agent the user names instead of the preferred order, SHALL never replace it silently, and SHALL ask the user when it has no match or fails.

#### Scenario: Override by family
- **GIVEN** a GPT and then a Claude preference for the work
- **WHEN** the user asks for Claude
- **THEN** the Claude preference is picked and the reason says it is an override

#### Scenario: Override by model or agent
- **GIVEN** an installed agent for the role that no preference for this level names
- **WHEN** the user names that agent or its model
- **THEN** that agent is picked

#### Scenario: Override without a match
- **GIVEN** an override that no installed agent of the role matches, or an agent of another role
- **WHEN** an agent is picked
- **THEN** none is returned, the reason names the override, and the skill asks the user

### Requirement: Unavailable model moves to the next preference
The system SHALL, on a provider or model error, pick the next preference on a model not yet tried for this work, and SHALL stop routing when none is left.

#### Scenario: Next preference after a provider error
- **GIVEN** three preferences of which the first two name the same model at different variants
- **WHEN** the first fails with a provider error
- **THEN** the third is picked

#### Scenario: Every preference unavailable
- **GIVEN** a task group whose preferences have all failed with provider errors
- **WHEN** the next agent is picked
- **THEN** none is returned, and the main session does the group itself and says so

### Requirement: Failed check escalates once
The system SHALL, when an implementer finished but its group's check fails, dispatch the same specification with the failing output to the first eligible preference of a higher level, at most once per group, and SHALL then hand the group to the main session.

#### Scenario: Failed check moves up a level
- **GIVEN** a normal task group whose check failed, no preference for hard work and one for heavy work
- **WHEN** the next agent is picked
- **THEN** the heavy preference is picked, also when it is the same model at a higher variant

#### Scenario: Second failed check stops routing
- **GIVEN** a task group that was already escalated once, or that has no higher preference
- **WHEN** its check fails
- **THEN** no agent is returned and the main session does the group

### Requirement: Scope blocker keeps the model
The system SHALL NOT pick another model when an implementer reports a blocker or a mismatch between specification and task; the main session takes the group, and asks the user when a requirement would change.

#### Scenario: Blocker not escalated
- **GIVEN** an implementer that returned blocked because it needs a path outside its list
- **WHEN** execute handles the result
- **THEN** no other agent is dispatched for that group and the main session takes it

### Requirement: Reviewer preferences keep independence
The system SHALL use reviewer preferences only to choose among reviewers of the family that did not edit, by diff size, and SHALL leave named reviewers, approval and verification as they are.

#### Scenario: Reviewer preference of the independent family
- **GIVEN** GPT-only edits, and a GPT and then a Claude reviewer preference for a normal diff
- **WHEN** the reviewer is picked
- **THEN** the Claude preference is picked, and on a large diff without its own preference the raised Claude reviewer is

#### Scenario: Guarded reviewer asks first
- **GIVEN** a picked reviewer preference on a guarded model
- **WHEN** the reviewer is picked
- **THEN** the result says the user must be asked and why, although the families do not overlap
