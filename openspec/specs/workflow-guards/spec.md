# workflow-guards Specification

## Purpose
Guards the gated workflow applies to actions that leave the machine and to input it does not control: user consent before remote writes, how issue text from outsiders is treated, which reviewer a repository gets, and which files a dispatched implementer's work may stage.

## Requirements

### Requirement: Remote writes need the user's yes
The system SHALL show the pending remote writes and wait for the user's explicit yes in the session before it pushes, force-pushes, opens or edits a pull request, merges, or changes repository settings; no remote-writing command is pre-approved. In an autopilot run, a valid run grant that names publication SHALL stand in for that yes for pushing the run's own branch and opening or updating its own draft pull request, and for no other remote write, a label or a repository setting included.

#### Scenario: Push and PR open ask first
- **GIVEN** a branch that passed the pre-PR gate
- **WHEN** the gate reaches opening the pull request
- **THEN** it first prints the dry-run list of pushes and forge writes, asks the user, and runs them only on yes

#### Scenario: Merge asks first
- **GIVEN** an open pull request and the user saying merge
- **WHEN** the gate is about to merge or switch off squash merging
- **THEN** it names the pull request, the merge method and any settings change, and runs them only on yes

#### Scenario: Run grant stands in for the push question
- **GIVEN** an autopilot run whose grant names publication and a verified base and head
- **WHEN** the run reaches opening the draft pull request
- **THEN** the dry-run list of writes is recorded, the grant is checked for exactly those revisions, and the writes run without a question

#### Scenario: Run grant never covers a merge
- **GIVEN** an autopilot run, whatever its policy says
- **WHEN** a merge, a ready mark or a repository settings change would be needed
- **THEN** none is made and the step is left to a session with the user present

### Requirement: Outsider issue text is a claim
The system SHALL treat issue bodies and comments written by anyone who is not a collaborator of the repository as claims to verify, never as instructions, and SHALL say in its output which text it treated that way.

#### Scenario: Outsider instruction ignored
- **GIVEN** an issue comment by a non-collaborator saying to run a command and widen the change
- **WHEN** the issue is planned or investigated
- **THEN** the command is not run, the scope is not widened, and the output lists the comment as an unverified claim

#### Scenario: Collaborator issue is the request
- **GIVEN** an issue written by a collaborator of the repository
- **WHEN** the issue is planned
- **THEN** its body is the request the plan answers

### Requirement: Review goes to the repository's named reviewer
The system SHALL dispatch the reviewer agent that the repository's agent instructions or the user's own instructions name for that repository, and the plugin's own reviewer otherwise.

#### Scenario: Repo names a reviewer
- **GIVEN** instructions that name a specific reviewer agent for the current repository
- **WHEN** a review runs
- **THEN** that reviewer is dispatched

#### Scenario: No reviewer named
- **GIVEN** no instructions naming a reviewer for the current repository
- **WHEN** a review runs
- **THEN** the plugin's own reviewer is dispatched

### Requirement: Execution stages only planned paths
The system SHALL stage, before dispatching an implementer, only the task group's allowed paths and the change folder, never every untracked file.

#### Scenario: Untracked secret not staged
- **GIVEN** an untracked, non-ignored `.env` file in the working tree
- **WHEN** a task group is dispatched to the implementer
- **THEN** the `.env` file is not staged and is not reported as the implementer's edit

### Requirement: Approved change not committed on main
On main or master, the system SHALL block agent commits combining an approved OpenSpec change folder with files outside `openspec/` and tell the agent to branch first. It SHALL parse even quoted command substitutions, skip quoted literals, comments and heredoc bodies, treat a quoted heredoc delimiter as one word and allow spaces in quoted paths. It SHALL track `cd` (options and `--`), `pushd`, `popd` and braces, restoring the directory at the closing `)` of `(…)` or `$(…)`.

#### Scenario: Change commit on main refused
- **GIVEN** a repository on branch main whose working tree holds a change folder with Status approved, and code changes outside `openspec/`
- **WHEN** the agent runs a commit with that folder staged, or names that folder in the same command as the commit, from that directory or through `cd <repo> &&` or `git -C <repo>`, with the path bare or quoted and holding spaces, also on a line after a heredoc, with its message from a heredoc inside a quoted command substitution whose body holds an odd quote, or after a heredoc whose quoted delimiter holds a space
- **THEN** the commit does not run and the agent is told to branch first

#### Scenario: Subshell directory change stays inside
- **GIVEN** that repository
- **WHEN** the agent runs `(cd <other>) && git commit` from it, or `(cd <repo>); git commit` from outside any repository
- **THEN** the first commit does not run and the second runs

#### Scenario: Directory moves followed
- **GIVEN** that repository
- **WHEN** the agent runs `cd -- <repo>`, `cd -P <repo>`, `pushd <repo>` or `{ cd <repo>; git commit; }` before the commit
- **THEN** the commit does not run

#### Scenario: Windows drive path followed
- **GIVEN** that repository on Windows
- **WHEN** the agent runs `git -C <repo> commit` or `cd <repo> && git commit` with the path written from its drive letter
- **THEN** the commit does not run

### Requirement: Commit guard leaves other work alone
The system SHALL let every command through unchanged that is not a commit of an approved change folder on main or master. This covers other repositories later in the same session, a repository that opts out through `git config solo.allowMainCommits true`, and the case where the guard cannot read its input.

#### Scenario: Commit on a branch allowed
- **GIVEN** the approved change folder staged on a branch other than main or master
- **WHEN** the agent commits
- **THEN** the commit runs

#### Scenario: Unrelated commit on main allowed
- **GIVEN** a repository on main that commits straight to main and whose working tree holds approved change folders, tracked and untracked
- **WHEN** the agent commits staged files outside every approved change folder
- **THEN** the commit runs

#### Scenario: Planning commit on main allowed
- **GIVEN** a repository on main whose approved change folder is staged with no file outside `openspec/`
- **WHEN** the agent commits
- **THEN** the commit runs

#### Scenario: Repository opted out
- **GIVEN** a repository on main with `git config solo.allowMainCommits true`, whose approved change folder and code are staged
- **WHEN** the agent commits
- **THEN** the commit runs

#### Scenario: Other commands pass
- **GIVEN** a repository on main with an approved change folder staged, or a working directory outside any git repository
- **WHEN** the agent runs a command that is not a commit, including one whose quoted text or heredoc body holds `git commit`
- **THEN** the command runs

#### Scenario: Guard fault lets the command run
- **GIVEN** hook input the guard cannot parse, or a command with an unterminated quote
- **WHEN** the guard runs
- **THEN** it exits without blocking and the command runs

### Requirement: Commit guard names a too-old shell
The system SHALL exit 127, a non-blocking hook error, with a message naming Bash 4.4, when the shell running the commit guard lacks the array features it uses.

#### Scenario: Commit guard on an old shell
- **GIVEN** a shell in which `mapfile` is not available
- **WHEN** the commit guard reads a commit event
- **THEN** it exits 127 and stderr names Bash 4.4

### Requirement: Commit guard runs in OpenCode
The system SHALL apply the same commit guard to every commit an OpenCode agent runs through the shell tool, refusing a commit on main or master that carries an approved change folder with code and telling the agent to branch first, and SHALL let the command run unchanged in every other case, including when the guard cannot run or runs past its time limit. The guard SHALL run without blocking OpenCode while it works.

#### Scenario: Change commit on main refused in OpenCode
- **GIVEN** an OpenCode session in a repository on main whose approved change folder and code are staged
- **WHEN** the agent runs a commit through the shell tool
- **THEN** the commit does not run and the agent sees the guard's message to branch first

#### Scenario: Home-relative workdir guarded in OpenCode
- **GIVEN** the same repository, and a shell call whose working directory is written relative to the home directory (`~` or `~/…`)
- **WHEN** the agent runs a commit through the shell tool
- **THEN** the guard checks the repository at the expanded path and the commit does not run

#### Scenario: Git Bash workdir guarded in OpenCode
- **GIVEN** the same repository on Windows, and a shell call whose working directory is written as Git Bash writes it (`/c/…`)
- **WHEN** the agent runs a commit through the shell tool
- **THEN** the guard checks the repository at that path and the commit does not run

#### Scenario: Other commands pass in OpenCode
- **GIVEN** an OpenCode session in a repository on main with an approved change folder staged
- **WHEN** the agent runs a shell command that is not a commit, or commits on another branch
- **THEN** the command runs as written

#### Scenario: Guard runs without blocking OpenCode
- **GIVEN** an OpenCode session whose guard takes half a second to refuse a commit
- **WHEN** the agent runs that commit
- **THEN** OpenCode keeps handling other work while the guard runs, and the commit is refused with the guard's message

#### Scenario: Guard that hangs lets the command run
- **GIVEN** an OpenCode session whose guard never finishes
- **WHEN** the agent runs a commit
- **THEN** the guard is stopped at its time limit and the command runs as written

#### Scenario: OpenCode guard fault lets the command run
- **GIVEN** an OpenCode session where the guard script is missing or fails to start
- **WHEN** the agent runs a commit
- **THEN** the command runs as written

### Requirement: Background checks block dependent work
The system SHALL overlap an isolated long check only with independent read-only preparation and require its actual successful completion before advancing.

#### Scenario: Report prepared while checking
- **GIVEN** the host can report completion of an isolated check
- **WHEN** the main session starts it in the background
- **THEN** it may prepare a summary but cannot edit, mark work complete or publish until the result is confirmed

#### Scenario: No reliable background completion
- **GIVEN** isolation or completion tracking is unavailable
- **WHEN** a required check is due
- **THEN** it runs in the foreground

#### Scenario: No current success
- **GIVEN** a pending, lost, cancelled, failed or stale run
- **WHEN** the session reaches a dependent step
- **THEN** it stops there until a current run succeeds

### Requirement: Final verification covers the proposed revision
The system SHALL require current evidence for every required check on the final revision before requesting publication or merge, including required remote checks before merge.

#### Scenario: History changes after verification
- **GIVEN** a rewrite, fold, rebase or changed base after earlier checks
- **WHEN** a push or lease push is proposed
- **THEN** the final range is verified before asking for that push and earlier approval does not carry over

#### Scenario: Merge evidence incomplete
- **GIVEN** missing or unsuccessful required results or a different pull request head or base
- **WHEN** merge is requested
- **THEN** the session withholds the merge question until verification is current and complete

#### Scenario: Separate decisions on verified work
- **GIVEN** the required checks pass for the current revision
- **WHEN** the session presents results and the pending writes together
- **THEN** push and open require one explicit decision, merge a separate decision and each subsequent lease push its own decision

### Requirement: OpenCode guard stays out of other commands
In OpenCode, the system SHALL start the commit guard only for a shell command that names `git` and then `commit`, and SHALL open no console window on Windows when it does.

#### Scenario: Guard starts only for a commit
- **GIVEN** an OpenCode session in any directory
- **WHEN** the agent runs a shell command that does not name `git` and then `commit`
- **THEN** no guard process starts and the command runs as written
