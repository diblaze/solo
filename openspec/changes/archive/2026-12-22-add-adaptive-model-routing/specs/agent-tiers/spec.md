## MODIFIED Requirements

### Requirement: Each role runs at its tier
The system SHALL run the explorer at the small tier with medium effort, the implementer at the middle tier with medium effort, and the planner and the reviewer at the large tier with high effort, whenever a skill dispatches them without a raise and, in OpenCode, no configured model preference applies.

#### Scenario: Role runs at its tier
- **GIVEN** a fresh install in either harness
- **WHEN** a skill dispatches the explorer, implementer, planner or reviewer without a raise
- **THEN** each runs at its tier and effort: explorer small and medium, implementer middle and medium, planner and reviewer large and high

### Requirement: Implementer raised by the task group
The system SHALL, unless a configured model preference applies in OpenCode, dispatch the implementer at high effort for a task group that changes the behavior of existing code, and at the large tier with high effort for a task group that is heavy but still fully specified.

#### Scenario: Behavior fix raises the implementer
- **GIVEN** an approved change whose task group changes how existing code behaves
- **WHEN** execute dispatches that group to the implementer
- **THEN** the implementer runs at the middle tier with high effort

#### Scenario: Heavy group on the large tier
- **GIVEN** a task group that touches many files or carries tricky logic and is fully specified
- **WHEN** execute dispatches it
- **THEN** the implementer runs at the large tier with high effort

#### Scenario: New code at the default tier
- **GIVEN** a task group that only adds new code
- **WHEN** execute dispatches it
- **THEN** the implementer runs at the middle tier with medium effort

### Requirement: Largest tier only on the user's yes
The system SHALL run any role on the largest tier only after the user approves it, also when a configured model preference names it, and SHALL say so and keep the role's usual choice when that tier is not installed.

#### Scenario: Fable approved but not installed
- **GIVEN** an OpenCode install with no model for the largest tier
- **WHEN** the user approves the largest tier for a plan
- **THEN** the planner runs on its usual tier and the gate summary says the largest tier is not installed
