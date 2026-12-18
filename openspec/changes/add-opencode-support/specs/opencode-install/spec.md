## Purpose
Installing solo's skills, agents and commit guard into OpenCode from a clone: where each lands, how the skill text is adapted to OpenCode's tools and IDs, which agent copies are generated per role and tier, and how their models are chosen without any provider built in.

## ADDED Requirements

### Requirement: Skills installed under a solo prefix
The system SHALL install every solo skill into the user's OpenCode skills directory as `solo-<name>`, replace each one on every run, delete a solo skill that no longer exists in the clone, and leave every other skill untouched.

#### Scenario: Skills installed with a solo prefix
- **GIVEN** an OpenCode config directory with no solo skills
- **WHEN** the installer runs
- **THEN** each skill of the clone is installed as `solo-<name>` with its scripts, and the installer prints each path it wrote

#### Scenario: Removed skill deleted
- **GIVEN** an earlier install that wrote `solo-old`, and a clone without an `old` skill
- **WHEN** the installer runs
- **THEN** `solo-old` is deleted and the installer says so

#### Scenario: Other skills left alone
- **GIVEN** a skill the user installed that solo did not write
- **WHEN** the installer runs
- **THEN** that skill is unchanged

### Requirement: Installed skill text uses OpenCode's tools
The system SHALL adapt each installed skill and agent text to OpenCode: every script path absolute and pointing at the installed script, every load-time command turned into a first step that runs it, questions to the user through the question tool, planner follow-ups through the subagent tool with the child's session ID, and skill and agent references written as OpenCode IDs, so that no Claude Code-only name or placeholder remains.

#### Scenario: Script path resolves in OpenCode
- **GIVEN** a skill step that runs one of solo's scripts, its own or another skill's
- **WHEN** the skill is installed
- **THEN** the step names an absolute path to an existing installed script

#### Scenario: Load-time read becomes a first step
- **GIVEN** a skill that shows the branch state at load in Claude Code
- **WHEN** the skill is installed
- **THEN** its text tells the agent to run that command first and read its output, and holds no load-time command line

#### Scenario: Claude-only names replaced
- **GIVEN** skills that ask the user, send a planner a follow-up, take arguments, or name a solo skill or agent
- **WHEN** they are installed
- **THEN** the installed text names the question tool, the subagent tool with the child's session ID, the request's arguments, and OpenCode skill and agent IDs, and contains no Claude Code-only tool name, path variable or skill reference

### Requirement: One agent per role and tier
The system SHALL generate one OpenCode subagent per solo role at its tier and effort, a raised copy for each role that names a raised effort, a copy per extra tier the role names, and SHALL deny file edits to every role that cannot edit in Claude Code, keeping each role's description and prompt.

#### Scenario: Agent per role
- **GIVEN** the four solo roles with their tiers and efforts
- **WHEN** the installer runs
- **THEN** each role is installed as an OpenCode subagent on its tier's model with its effort as the variant, with the role's description and prompt

#### Scenario: Raised and larger-tier copies
- **GIVEN** a role that names a raised effort and an extra tier
- **WHEN** the installer runs
- **THEN** a raised copy at the raised effort and a copy on the extra tier are installed next to the base agent

#### Scenario: Read-only role cannot edit
- **GIVEN** a role whose Claude Code tools hold neither Edit nor Write
- **WHEN** it is installed
- **THEN** its OpenCode agent denies every file edit

### Requirement: Models chosen by the user
The system SHALL take each tier's model from the user's solo models file, else from the newest catalog model of that tier that exactly one provider lists, SHALL refuse a required tier it cannot resolve or finds at several providers while leaving the previous install unchanged, and SHALL skip with a message a copy whose optional tier has no model.

#### Scenario: Tier mapped by the user
- **GIVEN** a models file that maps the large tier to a model
- **WHEN** the installer runs
- **THEN** every large-tier agent uses that model, whatever the catalog lists

#### Scenario: Tier picked from the catalog
- **GIVEN** no models file entry for the small tier, and a catalog in which one provider lists two versions of that tier
- **WHEN** the installer runs
- **THEN** the small-tier agents use the newer version, and the installer prints the pick

#### Scenario: Tier found at two providers refused
- **GIVEN** no models file entry for the middle tier, and a catalog in which two providers list it
- **WHEN** the installer runs
- **THEN** it exits non-zero naming both candidates and the models file line to add

#### Scenario: Required tier missing refused
- **GIVEN** an earlier install, and no model for the large tier in the models file or the catalog
- **WHEN** the installer runs
- **THEN** it exits non-zero naming the tier, and the previously installed skills and agents are unchanged

#### Scenario: Optional tier skipped
- **GIVEN** no model for the largest tier
- **WHEN** the installer runs
- **THEN** the copies on that tier are not installed, every other agent is, and the installer says which copies it skipped
