# game-development Specification

## Purpose

Building a game change across a server and a GPU workstation: where each task runs, what counts as evidence from the running game, who approves how it looks, and which engine skills and assets may be used.

## Requirements

### Requirement: Existing gates kept
The system SHALL place and hand over only a game change approved at the planning gate, and SHALL leave implementation, review, pull request and merge to the existing gates.

#### Scenario: Unapproved game change goes to planning
- **GIVEN** a game change that is missing or not approved
- **WHEN** the game skill runs
- **THEN** the planning gate is named as the next step, with task placement and acceptance roles as inputs, and no prompt is written

#### Scenario: Game handoff request goes to gamedev
- **GIVEN** an approved game change and a request for a prompt to take to the GPU workstation
- **WHEN** the skill is chosen
- **THEN** the game skill fires, and the plan, execute, pr-ready and app skills fire zero times

### Requirement: Game tasks placed by need
The system SHALL place each task group by its hard platform and tool needs first and otherwise keep it on the server, and SHALL move one to the workstation only for a GPU, interactive, capture or heavy need the server cannot meet now.

#### Scenario: Suitable game task stays on the server
- **GIVEN** a task that needs no GPU, screen or workstation-only tool, such as a script change with headless tests
- **WHEN** it is placed
- **THEN** it stays on the server however fast the workstation is, and a change made only of such tasks gets no handoff

#### Scenario: Hard need decides first
- **GIVEN** a task that needs a platform, tool or GPU the server lacks
- **WHEN** it is placed
- **THEN** it goes to the machine that has it, without a look at server load

#### Scenario: Workstation tasks share one handoff
- **GIVEN** a game change with task groups for both machines
- **WHEN** the work is ordered
- **THEN** the workstation's groups are joined into as few handoffs as their dependencies allow

#### Scenario: Acceptance checks assigned to roles
- **GIVEN** a game change about to be planned
- **WHEN** the planning gate receives the request
- **THEN** each acceptance check names the server, the workstation, the user or an optional platform

### Requirement: Heavy game work placed by current capacity
The system SHALL, before placing and again before starting a task that is heavy or whose fit is uncertain, read the server's currently free processor, memory, disk and load, and its GPU only when relevant, and SHALL NOT benchmark, probe another machine, disturb another service, or keep the readings in the repository or a prompt.

#### Scenario: Heavy game task checks capacity
- **GIVEN** a full asset import whose fit on the server is uncertain
- **WHEN** it is placed
- **THEN** current capacity is read with commands that change nothing, and the placement is shown with its one-line reason

#### Scenario: Light game task skips the check
- **GIVEN** a task that is clearly light
- **WHEN** it is placed
- **THEN** it stays on the server without a capacity check

#### Scenario: Busy server keeps its services
- **GIVEN** a server whose other services leave too little room for a heavy task
- **WHEN** the task is about to start
- **THEN** it is not started, fewer parallel jobs, a later run or the workstation is offered, and no service is stopped, restarted or limited

#### Scenario: Capacity cannot be read
- **GIVEN** a heavy task and a reading that fails or is missing
- **WHEN** it is placed
- **THEN** the gap is stated and the user is asked where it runs

### Requirement: Engine version matches
The system SHALL name the engine and its pinned version in every outbound prompt, and SHALL have the workstation compare its installed engine with it before opening the project.

#### Scenario: Engine version mismatch stops the workstation
- **GIVEN** a workstation whose engine version is not the pinned one
- **WHEN** its session starts
- **THEN** it reports both versions and does not open, upgrade or convert the project

### Requirement: Game evidence comes from the running game
The system SHALL ask for the views to capture and the scenario to play in the outbound prompt, and SHALL accept as evidence only what was played and captured from the game running at the returned commit.

#### Scenario: Game evidence complete
- **GIVEN** a finished workstation turn
- **WHEN** the return prompt is written
- **THEN** it adds to the shared return the engine version used, the scenario played and its result, and one capture per requested view

#### Scenario: View not captured
- **GIVEN** a requested view that could not be captured
- **WHEN** the return prompt is written
- **THEN** the view is reported missing with the reason, and no mock-up or generated image stands in

### Requirement: User approves appearance
The system SHALL ask the user to approve how the game looks from the returned captures, and SHALL count neither a passing check nor a model's own view of a capture as that approval.

#### Scenario: Appearance approved by the user
- **GIVEN** an accepted return with captures
- **WHEN** the server reaches the appearance check
- **THEN** it names the commit and each view, asks the user, and the plan's appearance task stays open without a yes

#### Scenario: Later change makes approval stale
- **GIVEN** an approved appearance and a later change to anything but the plan files
- **WHEN** the push of the pull request or the merge is asked for
- **THEN** the changed files are shown and a new capture is proposed before going on

#### Scenario: Rejected view is corrected
- **GIVEN** a view the user rejects
- **WHEN** the correction prompt is written
- **THEN** it names the view, what was seen, what is expected, and the views to capture again

### Requirement: Unconfigured platforms deferred
The system SHALL treat every platform machine beyond server and workstation as not configured until the user says it is ready, SHALL list its checks as deferred, and SHALL block completion only for a check the approved plan requires.

#### Scenario: Optional Apple check deferred
- **GIVEN** no ready Mac and an Apple check the plan does not require
- **WHEN** the work is reported
- **THEN** the check is listed as deferred and not run, no setup is proposed, and the change can complete

#### Scenario: Required Apple check blocks completion
- **GIVEN** no ready Mac and an Apple check the plan requires
- **WHEN** the change would be marked done
- **THEN** its task stays open, the change is not done, and the user is told why

### Requirement: Game skills optional
The system SHALL use a game or engine skill only when it is already installed and its permissions and licence were checked, and SHALL otherwise work from the repository's own commands and the engine's documentation.

#### Scenario: No engine skill installed
- **GIVEN** a session without any game or engine skill
- **WHEN** game work runs
- **THEN** it goes on with the repository's commands and proposes no installation

#### Scenario: Installed skill checked before use
- **GIVEN** an installed engine skill
- **WHEN** it would be used
- **THEN** its licence and the commands and access it asks for are read first, and one that installs, publishes or reaches another machine is not run without the user's yes

### Requirement: Asset and engine licences known
The system SHALL commit an asset, font, sound, package or generated file only when its source and licence are known and allow that use and its distribution in the repository, and SHALL leave engine licence activation to the user.

#### Scenario: Asset without a known licence held back
- **GIVEN** a new asset whose source or licence is unknown or does not allow distribution
- **WHEN** a commit is prepared
- **THEN** the asset is left out and reported

#### Scenario: Engine licence missing
- **GIVEN** a machine whose engine has no active licence
- **WHEN** a check needs the engine
- **THEN** the check is reported as not run, and no licence is activated, copied or shared
