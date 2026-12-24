# app-development Specification

## Purpose

Building a web, mobile or desktop app change across a Linux server, a Windows workstation and an optional Mac: where each task runs, what UI work starts from, and what counts as evidence for each target.

## Requirements

### Requirement: Existing gates kept
The system SHALL place and hand over only a change approved at the planning gate, and SHALL leave implementation, review, pull request and merge to the existing gates.

#### Scenario: Unapproved app change goes to planning
- **GIVEN** an app change that is missing or not approved
- **WHEN** the app skill runs
- **THEN** the planning gate is invoked with the targets and machine placement as inputs, and no prompt is written

#### Scenario: App handoff request goes to appdev
- **GIVEN** a request to split an approved app change between the server and the Windows workstation
- **WHEN** the skill is chosen
- **THEN** the app skill fires, and the plan, execute and pr-ready skills fire zero times

### Requirement: Work placed by need, Linux by default
The system SHALL give each task group one machine, chosen first by the platform or tool it cannot run without, and SHALL otherwise keep it on Linux.

#### Scenario: Ordinary app work stays on Linux
- **GIVEN** groups for a backend endpoint, ordinary UI code and headless UI tests
- **WHEN** they are placed
- **THEN** all of them are placed on Linux and no handoff is proposed

#### Scenario: Running UI goes to Windows
- **GIVEN** a group that needs a visible interactive app, GPU rendering, a heavy emulator Windows supports, or a Windows-only toolchain
- **WHEN** it is placed
- **THEN** it is placed on Windows

#### Scenario: Backend on Windows only on request
- **GIVEN** a backend group, and a user who has not asked for Windows
- **WHEN** it is placed
- **THEN** it stays on Linux; if Linux cannot run it, the user is asked before it moves

#### Scenario: Workstation checks batched
- **GIVEN** several groups that each need Windows
- **WHEN** the handoff is planned
- **THEN** they share one turn unless one depends on Linux work that comes later

### Requirement: Heavy work placed by current capacity
The system SHALL, when a movable task is heavy or its fit is uncertain, read the current machine's free processor, memory, disk and load, and its GPU only when the task uses one, and SHALL place the task by what is free then.

#### Scenario: Heavy task checked against free capacity
- **GIVEN** a heavy emulator run that Linux and Windows both support
- **WHEN** it is placed
- **THEN** the capacity free at that moment is read and shown with the choice, and it goes to Windows when it does not fit beside what is running

#### Scenario: Light task not measured
- **GIVEN** a small headless test run
- **WHEN** it is placed
- **THEN** it runs on Linux without a capacity check

#### Scenario: Capacity check changes nothing
- **GIVEN** an uncertain task
- **WHEN** capacity is read
- **THEN** no benchmark runs, no other machine is contacted, and no hardware detail is written to the repository or a prompt

### Requirement: Other services protected
The system SHALL run heavy work beside other services with limited parallelism, and SHALL NOT stop, restart or reconfigure a service to make room.

#### Scenario: Busy server not overloaded
- **GIVEN** a server whose free memory does not cover a heavy backend build
- **WHEN** the build is due
- **THEN** it is not started, and the user is offered fewer parallel jobs, a later run or Windows for this change

### Requirement: Apple work waits for a ready Mac
The system SHALL treat the Mac as not configured until the user says it is ready, and SHALL then give it only builds and tests that need Apple's tools.

#### Scenario: No Mac configured
- **GIVEN** an iOS target and no Mac the user has called ready
- **WHEN** the change is placed
- **THEN** its Apple-only checks are listed as deferred and no Mac setup is started

#### Scenario: Ready Mac gets Apple work only
- **GIVEN** a Mac the user has called ready and a change with iOS, Android and backend groups
- **WHEN** it is placed
- **THEN** only the groups that need Apple's tools go to the Mac

### Requirement: Target results stated as they are
The system SHALL report each target's check as passed, failed, not run or deferred, and SHALL block completion only for a target the approved plan requires.

#### Scenario: Optional target deferred
- **GIVEN** a deferred check the plan does not require
- **WHEN** the change is reported
- **THEN** the check is listed as deferred and the change can complete

#### Scenario: Required target blocks completion
- **GIVEN** a deferred, failed or unrun check the plan requires
- **WHEN** the change would be marked done
- **THEN** its task stays open, the change is not done and the user is told why

#### Scenario: Stand-in does not count
- **GIVEN** a required iOS check and a passing run in a narrow browser window or on Android
- **WHEN** the result is reported
- **THEN** the iOS check is still reported as not run or deferred

### Requirement: UI work starts from a committed contract
The system SHALL hand out UI work that calls a backend only at a commit holding the API contract, its fixtures and a passing headless check that the fixtures match the contract.

#### Scenario: UI handoff without a contract refused
- **GIVEN** a UI group that calls an endpoint with no committed contract or fixtures
- **WHEN** its handoff is requested
- **THEN** no outbound prompt is written and the missing piece is named

#### Scenario: Contract mismatch returned
- **GIVEN** a UI turn on Windows that finds the contract wrong or incomplete
- **WHEN** it continues
- **THEN** the mismatch is returned as a finding and neither contract nor backend is changed there

#### Scenario: App without a backend
- **GIVEN** a change that calls no backend
- **WHEN** its UI work is handed out
- **THEN** the prompt says no contract applies and the handoff goes on

### Requirement: Fixtures are synthetic
The system SHALL use only made-up fixture data, and SHALL NOT place secrets, production data or real user data in fixtures, prompts or captures.

#### Scenario: Fixture with real data refused
- **GIVEN** a fixture copied from production or holding a credential
- **WHEN** it would be committed or handed over
- **THEN** it is left out, and a made-up replacement is written

### Requirement: UI evidence comes from the running app
The system SHALL count a UI check as passed only from the app running at the returned commit on the named target, reported with the target and its version, the command, the steps taken, the result and a capture.

#### Scenario: UI evidence complete
- **GIVEN** a UI check run on a target
- **WHEN** the return prompt is written
- **THEN** it names the commit, target and version, command, steps, result and capture

#### Scenario: Capture missing
- **GIVEN** a UI check whose app did not start or could not be captured
- **WHEN** the return prompt is written
- **THEN** the check is reported as not run or failed with the reason, and no mock-up or generated image stands in

### Requirement: Commands come from the repository
The system SHALL take build, run and test commands from the repository's coding standard for any framework, and SHALL ask instead of guessing when they are missing.

#### Scenario: Repository without recorded commands
- **GIVEN** a repository that records no command for running a target
- **WHEN** that target's check is placed
- **THEN** the user is pointed to the coding-standard skill and no framework command is assumed
