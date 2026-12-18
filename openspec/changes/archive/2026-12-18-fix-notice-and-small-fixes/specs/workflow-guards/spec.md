## ADDED Requirements

### Requirement: Commit guard names a too-old shell
The system SHALL exit 127, a non-blocking hook error, with a message naming Bash 4.4, when the shell running the commit guard lacks the array features it uses.

#### Scenario: Commit guard on an old shell
- **GIVEN** a shell in which `mapfile` is not available
- **WHEN** the commit guard reads a commit event
- **THEN** it exits 127 and stderr names Bash 4.4

## MODIFIED Requirements

### Requirement: Approved change not committed on main
The system SHALL refuse an agent-run commit on the main or master branch when the commit carries the folder of an OpenSpec change whose Status is approved together with files outside `openspec/`, and SHALL tell the agent to switch to a new branch first. It SHALL read the command with shell quoting: quoted text, comments and heredoc bodies are not commands, command substitutions quoted or not are, a heredoc delimiter is one quoted word, and a quoted directory may hold spaces. It SHALL follow `cd` (with its options and `--`), `pushd`, `popd` and braces, and SHALL end a directory change made inside `( … )` or `$( … )` at its `)`.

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
