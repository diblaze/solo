# opencode-install Specification

## Purpose

Installing solo's skills, agents and commit guard into OpenCode from a clone: where each lands, how the skill text is adapted to OpenCode's tools and IDs, which agent copies are generated per role and tier, and how their models are chosen without any provider built in.

## Requirements

### Requirement: Skills installed under a solo prefix
The system SHALL install every solo skill into the user's OpenCode skills directory as `solo-<name>`, replace on every run each skill and agent an earlier run wrote, delete one that no longer exists in the clone, refuse before changing anything when a skill, agent or plugin path it would write exists and no earlier run wrote it, and leave every other skill, agent and plugin file untouched.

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

#### Scenario: Same-name skill not replaced
- **GIVEN** a `solo-<name>` skill with the name of a solo skill that no earlier run wrote
- **WHEN** the installer runs
- **THEN** it exits non-zero naming that path, and the skill and every agent are unchanged

#### Scenario: User agent in agents/solo kept
- **GIVEN** an agent file the user wrote in the solo agent directory, and an agent an earlier run wrote that the clone no longer has
- **WHEN** the installer runs
- **THEN** the user's file is unchanged and the earlier run's agent is deleted

#### Scenario: Same-name plugin not replaced
- **GIVEN** a plugin file with the name of a solo plugin that no earlier run wrote
- **WHEN** the installer runs
- **THEN** it exits non-zero naming that path, and the plugin and every agent are unchanged

#### Scenario: Same-name agent not replaced
- **GIVEN** a file in the solo agent directory with the name of a solo agent that no earlier run wrote
- **WHEN** the installer runs
- **THEN** it exits non-zero naming that path, and the file is unchanged

### Requirement: Installed skill text uses OpenCode's tools
The system SHALL adapt each installed skill and agent text to OpenCode: every script path absolute, single-quoted and pointing at the installed script, every load-time command turned into a first step that runs it, questions to the user through the question tool, planner follow-ups through the subagent tool with the child's session ID, and skill and agent references written as OpenCode IDs, so that no Claude Code-only name or placeholder remains.

#### Scenario: Script path resolves in OpenCode
- **GIVEN** a skill step that runs one of solo's scripts, its own or another skill's
- **WHEN** the skill is installed
- **THEN** the step names an absolute path to an existing installed script

#### Scenario: Spaced config path quoted
- **GIVEN** an OpenCode config directory whose path holds a space
- **WHEN** the installer runs
- **THEN** each installed command names its script as one quoted argument, and the arguments after it stay separate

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
The system SHALL take each tier's model from the user's solo models file, else from the newest catalog model of that tier that exactly one provider lists, SHALL refuse a required tier it cannot resolve or finds at several providers while leaving the previous install unchanged, and SHALL skip with a message a copy whose optional tier has no model or a pick it would refuse for a required tier.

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

#### Scenario: Optional tier at several providers skipped
- **GIVEN** every required tier mapped in the models file, and a catalog in which two providers list the largest tier, or none lists it in the named region
- **WHEN** the installer runs
- **THEN** it exits zero, the copies on that tier are not installed, and the installer names the candidates, the models file line to add and the copies it skipped

### Requirement: Variant pinned per tier
The system SHALL use a models file line's variant, when the line pins one, for every agent on that tier instead of the agent's effort. The variant `default` SHALL pin none: those agents name the model alone and run on its default.

#### Scenario: Variant pinned by the user
- **GIVEN** a models file line that maps a tier to a model with a variant
- **WHEN** the installer runs
- **THEN** every agent on that tier uses that model with that variant, whatever its effort, and the other tiers keep their effort as the variant

#### Scenario: Default variant pinned
- **GIVEN** a models file line that maps a tier to `<provider/model>#default`
- **WHEN** the installer runs
- **THEN** every agent on that tier names that model with no variant, and the other tiers keep their effort as the variant

### Requirement: Region variant chosen by the user
The system SHALL, when the models file or the environment names a region and any catalog model ID of a tier carries a prefix before `claude-`, keep only that region's models before picking the newest, and refuse naming the candidates when none is that region's. With no region named, it SHALL refuse naming the candidates when the newest model exists in several regions. Catalog IDs that all start with `claude-` SHALL ignore the region.

#### Scenario: Region variant picked by preference
- **GIVEN** no models file entry for the large tier, a catalog in which one provider lists the newest version in several regions, and a region named in the models file or the environment
- **WHEN** the installer runs
- **THEN** the large-tier agents use the variant of that region

#### Scenario: Region preference applied before the newest
- **GIVEN** no models file entry for the large tier, a catalog with `eu.claude-opus-4-8` and a newer `us.claude-opus-5` at one provider, and the region `eu` named
- **WHEN** the installer runs
- **THEN** the large-tier agents use `eu.claude-opus-4-8`; with the region `apac` named instead it exits non-zero naming both candidates and the models file line to add

#### Scenario: Region variants refused without a preference
- **GIVEN** the same catalog and no region named, or a region none of the variants has
- **WHEN** the installer runs
- **THEN** it exits non-zero naming the candidates and the models file line to add, and writes no agent

### Requirement: Manifest owns what the installer writes
The system SHALL refuse, before writing anything, a manifest path that is a directory, a dangling link or anything else than a regular file; SHALL replace the manifest only by renaming a finished file over it; and SHALL list in it every path the run may write before the first one is swapped in, so an interrupted run leaves no installed path unowned.

#### Scenario: Manifest that is not a regular file refused
- **GIVEN** a manifest path that is a directory, a dangling link, or a link to a device
- **WHEN** the installer runs
- **THEN** it exits non-zero naming the manifest, and installs no skill or agent and writes nothing through the link

#### Scenario: Interrupted install leaves its paths owned
- **GIVEN** an install interrupted after some skills were swapped in
- **WHEN** the installer runs again
- **THEN** it replaces those skills instead of refusing them as the user's, and the install completes

### Requirement: Installer checks its tools first
The system SHALL refuse to run on a shell older than Bash 4.4 before it writes anything, and SHALL warn when `jq` is not on `PATH`, since the installed scripts and the commit guard need it.

#### Scenario: Old shell refused
- **GIVEN** a shell older than Bash 4.4
- **WHEN** the installer runs
- **THEN** it exits non-zero naming Bash 4.4, and the OpenCode config directory is not created

#### Scenario: Missing jq warned
- **GIVEN** no `jq` on `PATH`
- **WHEN** the installer runs
- **THEN** it installs as usual and prints a warning that names `jq`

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
