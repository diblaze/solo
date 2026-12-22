## ADDED Requirements

### Requirement: Agent per configured route
The system SHALL install, for each model preference in the models file, one agent of its role on exactly that model and variant, reuse an agent of the role that already matches, and refuse a malformed preference or a name shared by two models before changing anything.

#### Scenario: Agent built for a route
- **GIVEN** an implementer preference for a model and variant that no tier uses
- **WHEN** the installer runs
- **THEN** an implementer agent on that model and variant is installed with the role's prompt and tool limits, its description names the model and family, and the installer prints it

#### Scenario: Route reuses a matching agent
- **GIVEN** two preferences for one model and variant, and one that equals a tier's agent
- **WHEN** the installer runs
- **THEN** the first two share one agent and the third adds none

#### Scenario: Malformed route refused
- **GIVEN** an earlier install, and a preference with an unknown role, a missing variant, an extra word, or a reviewer context other than normal and hard
- **WHEN** the installer runs
- **THEN** it exits non-zero naming the line, and the earlier install is unchanged

#### Scenario: Route name collision refused
- **GIVEN** two preferences whose different models give the same agent name
- **WHEN** the installer runs
- **THEN** it exits non-zero naming both models, and the earlier install is unchanged

#### Scenario: Install without routes unchanged
- **GIVEN** a models file with only tier, family and region lines
- **WHEN** the installer runs
- **THEN** it installs the same agents as before, and a removed preference's agent is deleted on the next run
