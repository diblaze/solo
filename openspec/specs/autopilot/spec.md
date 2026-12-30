# autopilot Specification

## Purpose

An opt-in unattended run that carries one request from plan to a draft pull request and the outputs it asked for, under a policy the user wrote, and that stops for a person at every decision the policy does not name.

## Requirements

### Requirement: Autopilot starts only on an explicit request
The system SHALL start an unattended run only when the user asks for autopilot by name, and SHALL leave the approval points of every other workflow unchanged.

#### Scenario: Autopilot request goes to autopilot
- **GIVEN** a request that names autopilot and asks for a change taken to a draft pull request without questions
- **WHEN** the skill is chosen
- **THEN** the autopilot skill fires and the ship skill fires zero times

#### Scenario: Ship request stays attended
- **GIVEN** a request to plan, build, ship, hand over game work or open a pull request that does not name autopilot
- **WHEN** the skill is chosen
- **THEN** the autopilot skill fires zero times

### Requirement: Policy is the user's own file
The system SHALL read what an unattended run may do from one policy file the user wrote outside every repository, SHALL never create or change that file, and SHALL refuse to run when it is missing, malformed, holds an unknown field, is a link, can be written by another account, lies inside a repository, or does not name the current repository.

#### Scenario: Policy names the repository
- **GIVEN** a well-formed policy owned by the user that names the current repository
- **WHEN** the policy is checked
- **THEN** it exits zero and prints that repository's base, granted steps and limits, and nothing else from the file

#### Scenario: Unsafe policy refused
- **GIVEN** a policy that is missing, not valid, a link, writable by group or others, inside a work tree, holding an unknown field, or silent on the current repository
- **WHEN** a run is started
- **THEN** it exits non-zero naming the defect and no run is recorded

#### Scenario: Policy left unchanged
- **GIVEN** a valid policy
- **WHEN** every run command has been used
- **THEN** the policy file's content and mode are what they were

### Requirement: Standing rules are never overridden
The system SHALL treat the policy as permission for Solo's own gates only. Where an instruction in force from the user, the host, the system or the repository asks for a person's decision, a fixed statement or a consent, the system SHALL start or continue only when that instruction itself carries an exception for autopilot written by its owner, SHALL otherwise refuse or pause naming the instruction, and SHALL NOT edit an instruction file or a host permission.

#### Scenario: Standing rule without an autopilot exception refuses the start
- **GIVEN** a standing instruction that asks for plan approval, a question before a push, consent per machine or a fixed statement that a person reviewed the code, with no exception for autopilot
- **WHEN** a run would start with an output that needs that step
- **THEN** no run is started, and the instruction and the step it blocks are named

#### Scenario: Exception written by the user is honoured
- **GIVEN** the same instruction with an exception for autopilot that the user wrote into it, such as a draft-only notice in place of the review statement
- **WHEN** a run starts
- **THEN** the run goes on within that exception and no further than it says

#### Scenario: Repository rule forbids a granted step
- **GIVEN** a policy that grants a step and a repository instruction that reserves it for a person
- **WHEN** the run reaches that step
- **THEN** the run pauses naming the instruction, and the step is not taken

#### Scenario: Instructions and host permissions left alone
- **GIVEN** a run that meets a blocking instruction or a host permission prompt
- **WHEN** it handles it
- **THEN** no instruction file and no permission setting is created or changed, the prompt is not worked around, and the run waits or pauses

### Requirement: Run is bound to its own work tree and branch
The system SHALL start a run only in a clean work tree on a branch other than the base that holds no commit beyond the base and does not exist on the remote, SHALL create or switch no branch or work tree itself, and SHALL refuse every later step taken from another work tree or branch.

#### Scenario: Start on an unfit checkout refused
- **GIVEN** a checkout on the base branch, a detached one, one with changed tracked files, a branch ahead of the base, or a branch the remote already holds
- **WHEN** a run is started
- **THEN** it is refused naming the defect and no run is recorded

#### Scenario: Step from another work tree or branch refused
- **GIVEN** an active run and a session in another work tree or on another branch
- **WHEN** a step is checked there
- **THEN** it is refused and the run's own work tree and branch are named

### Requirement: Run grant is scoped
The system SHALL record at the start a grant bound to one repository, work tree, branch, base revision, request, policy content and deadline, and SHALL take a decision as granted only while that run is active, before the deadline, under the same policy content, and for a step the policy names.

#### Scenario: Run started under a valid policy
- **GIVEN** a valid policy and a fit work tree with no active run
- **WHEN** a run is started with a request
- **THEN** a run is recorded with its repository, work tree, branch, base revision, deadline and limits, and its identifier and state line are printed

#### Scenario: Step not named pauses the run
- **GIVEN** an active run whose policy does not grant the step asked for
- **WHEN** the grant is checked for that step
- **THEN** it is refused, the run is paused with the step as the reason, and nothing is written outside the run's own state

#### Scenario: Policy changed during the run
- **GIVEN** an active run and a policy whose content differs from the one recorded at the start
- **WHEN** any step is checked
- **THEN** it is refused and the run is paused naming the changed policy

#### Scenario: Deadline passed
- **GIVEN** a run whose deadline has passed
- **WHEN** any step is checked
- **THEN** it is refused and the run is shown as expired

#### Scenario: Second run in the same work tree refused
- **GIVEN** a work tree with an active or paused run
- **WHEN** another run is started there
- **THEN** it is refused naming the existing run

### Requirement: Limits bound the run
The system SHALL count attempts per step, agent dispatches and builds against the policy's limits, and SHALL refuse and pause the run at the first one exceeded.

#### Scenario: Attempt limit reached
- **GIVEN** a step already granted as many times as the policy allows
- **WHEN** it is asked for again
- **THEN** it is refused and the run is paused naming the step and the limit

#### Scenario: Dispatch budget spent
- **GIVEN** a run that has recorded as many agent dispatches as the policy allows
- **WHEN** another dispatch is recorded
- **THEN** it is refused before the dispatch and the run is paused naming the budget

### Requirement: Grant approves only a plan without open decisions
The system SHALL take the grant as the plan's approval only when the plan passes validation, lists no open question, is one pull request and keeps an unticked task that belongs to the user, and SHALL otherwise pause before any issue is created or code is written.

#### Scenario: Clean plan approved by the grant
- **GIVEN** a validated draft plan with no open question, one pull request and a user-owned acceptance task
- **WHEN** the plan step is checked
- **THEN** it is granted, and the tracking issue is created as on a person's approval

#### Scenario: Plan grant survives only unchanged scope
- **GIVEN** a previously approved plan
- **WHEN** its contents change beyond ordinary task ticks, or reapproval fails
- **THEN** the old grant cannot authorize execution or completion, including after resume

#### Scenario: Ambiguous issue creation pauses recovery
- **GIVEN** a grant for a validated plan and a tracking issue request whose outcome is unknown
- **WHEN** a session recovers the run
- **THEN** it requires reconciliation before proceeding and never creates another issue automatically

#### Scenario: Open question pauses before approval
- **GIVEN** a draft plan that lists an open question
- **WHEN** the plan step is checked
- **THEN** it is refused, the run is paused naming the open question, and no issue is created

#### Scenario: Stacked plan pauses
- **GIVEN** a draft plan split into several pull requests, or one with no user-owned acceptance task
- **WHEN** the plan step is checked
- **THEN** it is refused and the run is paused naming the reason

### Requirement: Unanswered question pauses the run
The system SHALL pause the run, record the reason and write nothing further whenever a step needs an answer the grant does not name, and SHALL decline a model that needs the user's consent instead of asking.

#### Scenario: Review not independent pauses the run
- **GIVEN** a run whose review did not run, is not independent, or left a critical finding unresolved, or whose check still fails after the fix attempt
- **WHEN** the run reaches the next step
- **THEN** it pauses with that reason and no commit is published

#### Scenario: Guarded model declined without asking
- **GIVEN** a pick that needs the user's consent for its model
- **WHEN** the run would dispatch it
- **THEN** the model counts as declined, the next eligible pick is used, and no question is asked

### Requirement: Run state survives the session
The system SHALL keep a run's state in private local storage outside the repository, SHALL print its state and recorded step on request so another session continues it, and SHALL return a paused or expired run to work only on the user's request.

#### Scenario: Interrupted run continues from its recorded step
- **GIVEN** an active run whose session ended
- **WHEN** a new session in that work tree asks for the status
- **THEN** the run's state line, recorded step, revisions, requested outputs and remaining limits are printed, and no new grant is recorded

#### Scenario: Paused run resumes on the user's request
- **GIVEN** a paused or expired run and the user asking to resume it
- **WHEN** it is resumed
- **THEN** it is active again with a new deadline, its counters kept, and the current policy content recorded

#### Scenario: Keep-working command grants nothing
- **GIVEN** a host command that keeps a session working toward an objective
- **WHEN** the run is started
- **THEN** the user is shown an objective that ends on the run's printed state, every step is still decided from the recorded grant, and a run whose turns stopped or whose goal paused stays as recorded until its status is read again

### Requirement: Requested outputs decide success
The system SHALL record at the start the outputs the request asks for, namely a draft pull request, a playable build for a named platform with its views, and a remote check, SHALL refuse a start whose outputs the policy cannot deliver, and SHALL report a run as finished only when every recorded output holds for the published revision.

#### Scenario: Requested outputs recorded at the start
- **GIVEN** a request for a draft pull request and a playable build for one platform with two views
- **WHEN** the run is started
- **THEN** those outputs, the platform and the views are recorded with the run and printed with its status

#### Scenario: Request the policy cannot deliver refused at the start
- **GIVEN** a requested output whose step the policy does not grant, a playable build for a platform the policy names no runner for, or a build or remote check without a draft pull request
- **WHEN** the run is started
- **THEN** it is refused naming the output and no run is recorded

#### Scenario: Missing, stale or failed output blocks success
- **GIVEN** a run with a requested output that is missing, was not run, failed, or was accepted for a revision other than the published one
- **WHEN** the run is finished
- **THEN** it is refused, the run is paused naming that output, and it is never shown as finished

### Requirement: Publication is a verified draft
The system SHALL publish only the revision whose every commit passed the check in this run, only by pushing the run's own branch and opening or updating its own draft pull request, with text that says no person has reviewed it, carries the user's own notice and lists what is pending, and SHALL NOT merge, mark the pull request ready, complete or fold the change, or state that a person reviewed, tested or approved anything.

#### Scenario: Verified revision published as a draft
- **GIVEN** a run whose branch passed the check at every commit for one base and head, with a completed independent review
- **WHEN** publication is checked for that base and head
- **THEN** it is granted and the pull request is opened as a draft

#### Scenario: Unverified revision refused
- **GIVEN** a base or head other than the verified pair, or no recorded review
- **WHEN** publication is checked
- **THEN** it is refused before any push and the run is paused

#### Scenario: Write outside the run's branch and draft refused
- **GIVEN** a list of pending writes that holds a push to another branch, a change to another pull request, a label to create or a repository setting to change
- **WHEN** publication is checked
- **THEN** it is refused before any write, and the run is paused naming the write

#### Scenario: Draft body states what is pending
- **GIVEN** a run ready to publish
- **WHEN** the draft text is produced
- **THEN** it holds the statement that no person reviewed it, the user's notice, the verified revision, the review result, the state of each requested output and the pending human steps, refers to the tracking issue without closing it, and a body without that text or with a closing line is refused

#### Scenario: Publish grant without the user's notice refused
- **GIVEN** a policy that grants publication and carries no notice for unreviewed drafts
- **WHEN** the policy is checked
- **THEN** it is refused naming the missing notice

#### Scenario: Run never merges or completes
- **GIVEN** a published draft with every unattended task done
- **WHEN** the run ends
- **THEN** the change is not marked done, its specs are not folded, the pull request is a draft and no merge is attempted

### Requirement: Acceptance belongs to a person
The system SHALL leave the review of the draft, the approval of appearance, completion, the ready mark and the merge to a session with the user present, and SHALL keep the user-owned task open until then.

#### Scenario: Appearance stays unapproved
- **GIVEN** a game change with accepted captures
- **WHEN** the run ends
- **THEN** the appearance task is open, the draft lists appearance as pending, and no model's view of a capture is recorded as approval

#### Scenario: Acceptance needs the user present
- **GIVEN** a finished run
- **WHEN** the user asks to accept the draft
- **THEN** every remaining gate asks its usual questions, the grant answers none of them, and Solo does not mark the pull request ready

### Requirement: Playable build is proven at the published revision
The system SHALL run, for a requested playable build, only the runner the policy names for that platform and only on the published verified revision. It SHALL accept the build only for that revision and platform, with a passed launch check on the packaged build, a package fetched back from its private location whose bytes match its digest, and one matching capture per requested view, and SHALL void the build when the revision changes.

#### Scenario: Playable build accepted for the published revision
- **GIVEN** a published verified revision and a runner whose manifest names that revision and platform, a passed launch check, a fetched package matching its digest, how to launch it and one capture per requested view
- **WHEN** the build runs
- **THEN** the build is recorded for that revision and the draft text shows it as passed there

#### Scenario: Evidence for another revision or platform refused
- **GIVEN** a manifest that names another revision or another platform than the one requested
- **WHEN** the build runs
- **THEN** the build is refused and reported as failed with the reason

#### Scenario: Build without a passed launch check refused
- **GIVEN** a manifest with no checks, without the launch check, or with any check that did not pass
- **WHEN** the build runs
- **THEN** the build is refused naming the check

#### Scenario: Package missing or not matching its digest refused
- **GIVEN** a manifest with no package, no private location, no launch instruction, or a fetched package that is absent, empty, a link, outside the run's folder or whose bytes differ from the digest
- **WHEN** the build runs
- **THEN** the build is refused naming the defect

#### Scenario: Missing or altered capture refused
- **GIVEN** a requested view with no capture, a capture that is a link, lies outside the run's folder, is not an image or does not match its digest
- **WHEN** the build runs
- **THEN** the build is refused naming the view, and nothing stands in for it

#### Scenario: Unpublished revision not built
- **GIVEN** a verified revision the remote branch does not hold
- **WHEN** the build is asked for
- **THEN** it is refused and the runner is not started

#### Scenario: Runner no longer trusted is not run
- **GIVEN** a runner that is no longer an absolute path to a file only the user can change, outside the work tree
- **WHEN** the build is asked for
- **THEN** nothing is run and the build is reported as not run with the reason

#### Scenario: Later fix voids the build
- **GIVEN** an accepted build and a newly verified head
- **WHEN** the status or the draft text is produced
- **THEN** the build is shown as stale and not as passed

### Requirement: Package location stays private
The system SHALL give the package's location only to the user in the session and in the run's private state, and SHALL keep it and every local path out of the repository, commits, the issue and the pull request.

#### Scenario: Final report gives the private package
- **GIVEN** a finished run with an accepted playable build
- **WHEN** the final report and the draft text are produced
- **THEN** the report holds the pull request address, the package's private location, its digest and how to launch it, and the draft text holds neither the location nor any local path

### Requirement: Remote check runs through the configured fleet
The system SHALL send a requested remote check only as the named check the policy lists for the repository, at the published revision and by the fleet tool's own rules, SHALL count it as passed only for a result with the same task, revision and check name and a success status, and SHALL NOT use the fleet to carry a package or to start an agent session.

#### Scenario: Remote check passed for the published revision
- **GIVEN** a result for the queued task that names the published revision, the policy's check and success
- **WHEN** the result is recorded
- **THEN** the remote check is shown as passed for that revision

#### Scenario: Result without a queued task refused
- **GIVEN** a grant for the named remote check at the published revision
- **WHEN** a result arrives before the session records the task identifier returned by the fleet
- **THEN** the run pauses without accepting the result

#### Scenario: Remote result for another revision refused
- **GIVEN** a result whose task, revision or check name differs from what was queued
- **WHEN** the result is recorded
- **THEN** it is refused and the run is paused naming the mismatch

#### Scenario: Lost remote check is not a pass
- **GIVEN** a result that is failed, canceled, expired, lost or still running at the wait limit
- **WHEN** the result is recorded
- **THEN** the remote check is shown as failed or not run, it is sent again only within the attempt limit, and the run cannot finish while it is requested

#### Scenario: Fleet tool unavailable
- **GIVEN** a requested remote check and a session without the fleet tool
- **WHEN** the run reaches the remote check
- **THEN** it is reported as not run, no other channel stands in, and no handoff prompt is written

#### Scenario: Remote check precedes the requested build
- **GIVEN** a request for both a remote check and a playable build
- **WHEN** the check has not passed for the published head
- **THEN** the build is refused without spending a build attempt

#### Scenario: Pending check stays bound to its dispatch
- **GIVEN** a remote task waiting for a result
- **WHEN** the session tries to verify or publish again, or resume with different workflow or tags
- **THEN** the run refuses that step and cannot accept a result under a different policy target

#### Scenario: Matching result survives a moved base
- **GIVEN** a queued task for the published head and a matching successful result
- **WHEN** the base moves or a publication check fails while recording the result
- **THEN** the run pauses with the result preserved for that head and requires current verification and publication before finishing
