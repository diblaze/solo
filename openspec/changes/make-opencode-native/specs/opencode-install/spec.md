## ADDED Requirements
### Requirement: Install needs no Claude Code
The system SHALL install every skill, every required agent and the commit guard into OpenCode without running or downloading Claude Code, also when every required tier is mapped to a model of another family, and SHALL install no script or plugin that runs the Claude Code command.

#### Scenario: Install without Claude Code
- **GIVEN** a machine where running or downloading Claude Code fails, a catalog without any Claude model, and a models file that maps the three required tiers to other models
- **WHEN** the installer runs
- **THEN** it exits zero without trying either, every skill, the four roles and the commit guard are installed on the mapped models, and no installed script or plugin runs the Claude Code command

### Requirement: Raised dispatch named as an agent
The system SHALL, in installed skill text, name the installed agent for every dispatch at a raised effort or a larger tier, and SHALL leave no separate effort parameter and no bare model name as a dispatch parameter.

#### Scenario: Raised dispatch names its agent
- **GIVEN** skills that raise the implementer, the planner or the reviewer
- **WHEN** they are installed
- **THEN** the text names the raised, larger-tier or largest-tier agent for each raise, the largest tier still only on the user's yes, and holds no separate effort parameter and no bare model name as a dispatch parameter

### Requirement: Claude Code-only steps left out
The system SHALL leave out of installed skill text every step that applies only in Claude Code or needs its command, and SHALL keep the solo check that covers the same step.

#### Scenario: Claude Code-only step left out
- **GIVEN** the map skill, whose verification in Claude Code also runs that tool's plugin validation
- **WHEN** it is installed and used on a plugin repository
- **THEN** its verification needs only solo's map check, which still refuses a map file in a plugin's definition folders, and no installed step calls for the Claude Code command
