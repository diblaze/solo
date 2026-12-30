# machine-handoff Specification

## Purpose

Carrying one approved change between machines through Solo's gates: which commit is handed over, who may write, what each prompt holds, and what the receiving side may trust.

## Requirements

### Requirement: Handoff names a verified commit
The system SHALL give out a branch and its full commit ID only when the working tree is clean, untracked files included, the branch is a feature branch, and the remote branch points at that commit.

#### Scenario: Clean pushed commit handed out
- **GIVEN** a clean feature branch whose remote branch is at the same commit
- **WHEN** the handoff check runs
- **THEN** it exits zero, prints the branch and the full commit ID, and changes nothing

#### Scenario: Dirty tree refused
- **GIVEN** a feature branch with an edited, staged or untracked file
- **WHEN** the handoff check runs
- **THEN** it exits non-zero, names the file and prints no commit

#### Scenario: Unpushed commit refused
- **GIVEN** a feature branch that the remote lacks or holds at another commit
- **WHEN** the handoff check runs
- **THEN** it exits non-zero, says the remote does not hold the commit and prints no commit

#### Scenario: Unreachable remote refused
- **GIVEN** a clean feature branch and a remote that is missing or cannot be read
- **WHEN** the handoff check runs
- **THEN** it exits non-zero, says the remote could not be checked and prints no commit

#### Scenario: Unfit branch refused
- **GIVEN** a checkout on the default branch, or a detached one
- **WHEN** the handoff check runs
- **THEN** it exits non-zero and says a feature branch is needed

### Requirement: Returned commit is checked
The system SHALL accept a returned commit only when it is the current checkout, the tip of the pushed branch, and the sent commit or a descendant of it.

#### Scenario: Returned commit accepted
- **GIVEN** a returned commit that is checked out, is the remote branch's tip and descends from the sent commit
- **WHEN** the return check runs
- **THEN** it exits zero and lists the commits added since the handoff

#### Scenario: Check-only return accepted
- **GIVEN** a turn that only ran checks and returns the sent commit itself
- **WHEN** the return check runs
- **THEN** it exits zero and says no commits were added

#### Scenario: Stale or unrelated return refused
- **GIVEN** a returned commit that is not the remote branch's tip, or does not build on the sent commit
- **WHEN** the return check runs
- **THEN** it exits non-zero and says which condition failed

#### Scenario: Malformed commit refused
- **GIVEN** a shortened commit ID, an option-like value or a missing argument
- **WHEN** the return check runs
- **THEN** it exits 2 before any remote call

### Requirement: One writer at a time
The system SHALL let only the machine holding the handoff edit the branch, until the work returns or the user takes the branch back and voids the prompt.

#### Scenario: Sender stops writing while work is out
- **GIVEN** an outbound prompt handed over and no return yet
- **WHEN** the sending session is asked to edit that branch
- **THEN** it does not edit and names the two ways to get the branch back

### Requirement: Each machine uses its own checkout
The system SHALL have each machine work in its own worktree on its own native disk, with its own dependency and build caches, starting from exactly the commit in the prompt.

#### Scenario: First visit to a branch
- **GIVEN** a receiving clone without the branch
- **WHEN** the fetched branch matches the sent commit
- **THEN** a new native worktree is created without disturbing other checkouts

#### Scenario: Receiver checkout differs from the prompt
- **GIVEN** a receiving checkout that is dirty or not at the named commit after a fast-forward
- **WHEN** the receiving session starts
- **THEN** it stops and reports, without resetting, stashing or forcing anything

#### Scenario: Shared checkout refused
- **GIVEN** a checkout that lives on another machine's disk or is mounted from another operating system
- **WHEN** the receiving session starts
- **THEN** it asks for a native worktree and does not build there

### Requirement: Prompts stand alone
Whenever another machine needs to act, the system SHALL provide a self-contained, copy-paste-ready prompt in a fenced block addressed to the receiving session. This applies in every direction, including returns and corrections, in either supported host, without private details.

#### Scenario: Outbound prompt complete
- **GIVEN** a verified commit
- **WHEN** the outbound prompt is written
- **THEN** it holds the change, branch, full commit ID, the named task groups, the checks to run, the stop conditions and the return format

#### Scenario: Another machine must act
- **GIVEN** any session needs a different machine to take action
- **WHEN** it sends work, returns evidence or asks for corrections
- **THEN** it includes a fenced prompt naming the destination, repository, task, checks, stop conditions and what to send back, with the verified branch and commit for code work

#### Scenario: Prompt pasted into the other host
- **GIVEN** a prompt written in one host and pasted into the other
- **WHEN** the receiving session reads it
- **THEN** it names Solo's skills without either host's command syntax

#### Scenario: Private details left out
- **GIVEN** a session that knows hostnames, addresses, home paths, account names or credentials
- **WHEN** any handoff prompt is written
- **THEN** none of them appears in it

### Requirement: Return carries evidence
The system SHALL have the receiving machine return the final pushed commit with each check's command and result, the models that edited, its review result, and everything not done.

#### Scenario: Return prompt complete
- **GIVEN** a finished turn
- **WHEN** the return prompt is written
- **THEN** every item is filled from what was run, and a check that did not run says so with the reason

### Requirement: Failed return is corrected in place
The system SHALL answer a failed check or a finding that needs the other machine with a correction prompt on the same branch, and SHALL send a changed requirement back to the planning gate.

#### Scenario: Failed return becomes a correction prompt
- **GIVEN** a returned check that failed
- **WHEN** the correction prompt is written
- **THEN** it holds a newly verified commit, what was seen, what is expected and the checks to repeat

#### Scenario: Changed requirement goes back to planning
- **GIVEN** a return that shows a requirement must change
- **WHEN** the next step is chosen
- **THEN** no correction prompt is written and the planning gate is named

### Requirement: Machines stay under the user's control
The system SHALL pass work between machines only as text the user copies, and SHALL NOT connect to, probe, configure or install anything on another machine. In an autopilot run it MAY start, on the published revision, only the build runner and the named remote check that the user's policy lists for the repository, and SHALL send no implementation work that way.

#### Scenario: Missing tool reported
- **GIVEN** a receiving machine that lacks a tool the turn needs
- **WHEN** the turn starts
- **THEN** the missing tool is reported back and nothing is installed

#### Scenario: Work for another machine pauses autopilot
- **GIVEN** an autopilot run whose next open task group belongs to another machine
- **WHEN** the run reaches that group
- **THEN** it pauses naming the group and the machine, starts no agent session elsewhere and writes no handoff prompt

### Requirement: Push and merge approved separately
The system SHALL show each handoff push and wait for the user's yes on the machine that pushes, SHALL never force-push for a handoff, and SHALL treat that yes as covering neither another push nor the merge.

#### Scenario: Handoff push asks first
- **GIVEN** committed work that is not pushed
- **WHEN** a handoff is requested
- **THEN** the push is shown and the user asked, and without a yes nothing is pushed and no prompt is written

#### Scenario: Push yes does not cover the merge
- **GIVEN** a handoff push the user approved
- **WHEN** the pull request is ready to merge
- **THEN** the merge is asked for on its own

### Requirement: Reported models are a claim
The system SHALL show the editing models another machine reported as reported, SHALL NOT record them as local evidence, and SHALL leave the review to ask about edits it cannot attribute.

#### Scenario: Reported models shown as a claim
- **GIVEN** returned work whose editor records exist only on the other machine
- **WHEN** it is reviewed
- **THEN** the user sees the reported models and review result marked as reported, and the review is not called independent on their strength

### Requirement: Turn covers only its named groups
The system SHALL, when execution is given named task groups, implement and commit only those, and SHALL leave the other groups open and the change not done.

#### Scenario: Other machine's groups left open
- **GIVEN** an approved change with one group for this machine and one for another
- **WHEN** execution is started for this machine's group
- **THEN** only that group is worked and ticked, and the change is not marked done

### Requirement: LFS content travels with the commit
The system SHALL refuse to give out or accept a commit when the repository uses Git LFS and the tool is missing or a file is only a pointer, and SHALL need no LFS tool otherwise.

For this check, a regular file containing a complete LFS pointer counts as unresolved even if its tracking rule was removed. This includes literal pointer fixtures. Empty files and indexed symlinks do not require LFS content.

#### Scenario: Missing LFS content refused
- **GIVEN** a repository that uses Git LFS, without the LFS tool or with a file present only as a pointer
- **WHEN** the handoff or return check runs
- **THEN** it exits non-zero naming the missing tool or the file

#### Scenario: Repository without LFS needs no LFS tool
- **GIVEN** a repository that does not use Git LFS and a machine without the LFS tool
- **WHEN** the handoff check runs on a clean pushed branch
- **THEN** it exits zero and reports that LFS is not used

#### Scenario: Receiver without LFS content stops
- **GIVEN** an outbound prompt that says the repository uses Git LFS, and a receiving checkout that still holds pointers after fetching
- **WHEN** the receiving session starts
- **THEN** it reports the files and does not build or commit
