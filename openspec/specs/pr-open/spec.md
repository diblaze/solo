# pr-open Specification

## Purpose
Opening a pull request from a prepared branch: the PR carries a type label derived from its commits and is assigned to the person opening it, the repo gets the label when it lacks one, re-running updates the existing PR instead of duplicating it, and the body is checked for the issue it must close.

## Requirements

### Requirement: PR type label follows the commit subjects
The system SHALL label the pull request `type:feat` when any commit subject ahead of the base starts with `feat` (optionally scoped or marked breaking), else `type:bug` when any starts with `fix`, else `type:chore`.

#### Scenario: Feature commit present
- **GIVEN** a branch ahead of base whose subjects are `docs(spec): fold x`, `fix(a): b` and `feat(a)!: c`
- **WHEN** the pull request is opened
- **THEN** it carries exactly the label `type:feat`

#### Scenario: Fix without feature
- **GIVEN** a branch whose subjects are `fix(a): b` and `docs: c`
- **WHEN** the pull request is opened
- **THEN** it carries exactly the label `type:bug`

#### Scenario: Neither feature nor fix
- **GIVEN** a branch whose subjects are `docs(spec): fold x` and `chore: y`
- **WHEN** the pull request is opened
- **THEN** it carries exactly the label `type:chore`

### Requirement: PR is assigned to its opener
The system SHALL assign the pull request to the authenticated user and print the PR URL.

#### Scenario: New PR assigned
- **GIVEN** a branch with commits ahead of base and no open pull request
- **WHEN** the pull request is opened with a title and body
- **THEN** the branch is pushed with upstream tracking, the PR is created against the given base with that title, body, type label and the opener as assignee, and its URL is printed

### Requirement: Missing type label is created first
The system SHALL create the derived `type:*` label with a fixed colour and description when the repository lacks it, and SHALL leave an existing label untouched.

#### Scenario: Label absent in repository
- **GIVEN** the repository has no `type:feat` label
- **WHEN** a feature branch is opened as a pull request
- **THEN** `type:feat` is created before the PR is labelled

#### Scenario: Label already present
- **GIVEN** the repository has a `type:chore` label with its own colour
- **WHEN** a chore branch is opened as a pull request
- **THEN** no label is created or modified

### Requirement: Re-run updates the open PR
The system SHALL, when the branch already has an open pull request, push with lease protection and set that PR's base, title, body, type label (removing any other `type:*` label) and assignee instead of creating another.

#### Scenario: Existing open PR
- **GIVEN** the branch already has open pull request 7
- **WHEN** the pull request is opened again
- **THEN** the push uses force-with-lease, PR 7 gets the given base, title and body, gains the type label and loses any other `type:*` label, gains the opener as assignee, no new PR is created, and PR 7's URL is printed

### Requirement: Body closes the archived change's issue
The system SHALL refuse to open the pull request when the branch adds an archived change whose `Issue:` line names an issue `owner/repo#n` and the body lacks `Closes owner/repo#n`, or whose `Issue:` line is neither `owner/repo#n` nor `none`.

#### Scenario: Body missing Closes
- **GIVEN** the branch adds `openspec/changes/archive/*/proposal.md` with `Issue: owner/repo#12` and the body has no `Closes owner/repo#12`
- **WHEN** the pull request is opened
- **THEN** nothing is pushed or created and the error names `Closes owner/repo#12`

#### Scenario: Body carries Closes
- **GIVEN** the same archived change and a body containing `Closes owner/repo#12`
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Closes of another issue does not count
- **GIVEN** the branch adds an archived change with `Issue: owner/repo#1` and the body only has `Closes owner/repo#12`
- **WHEN** the pull request is opened
- **THEN** nothing is pushed or created and the error names `Closes owner/repo#1`

#### Scenario: Run from a subdirectory
- **GIVEN** the same archived change with `Issue: owner/repo#12`, a body without it, and the script started from a subdirectory
- **WHEN** the pull request is opened
- **THEN** the check still runs and nothing is created

#### Scenario: Malformed Issue line refused
- **GIVEN** the branch adds an archived change with `Issue: #12`
- **WHEN** the pull request is opened with any body
- **THEN** nothing is pushed or created and the error names the `Issue:` line

#### Scenario: Archived change without issue
- **GIVEN** the branch adds an archived change with `Issue: none`
- **WHEN** the pull request is opened with any body
- **THEN** the PR is created

### Requirement: Preconditions are checked before any remote action
The system SHALL refuse, without pushing or calling the forge, when the current branch is the base, when no commits are ahead of the base, when a tracked file has staged or unstaged changes, or when title or body file is missing. Untracked files SHALL NOT block opening.

#### Scenario: On the base branch
- **GIVEN** the current branch is the base
- **WHEN** opening is attempted
- **THEN** it exits non-zero naming the branch and nothing is pushed

#### Scenario: No commits ahead
- **GIVEN** a branch at the same commit as base
- **WHEN** opening is attempted
- **THEN** it exits non-zero and nothing is pushed

#### Scenario: Dirty working tree
- **GIVEN** a branch ahead of base with an uncommitted change to a tracked file, staged or not
- **WHEN** opening is attempted
- **THEN** it exits non-zero naming the dirty tree and nothing is pushed

#### Scenario: Untracked file allowed
- **GIVEN** a clean branch ahead of base plus an untracked, non-ignored file
- **WHEN** opening is attempted
- **THEN** the PR is created and the untracked file is not pushed

#### Scenario: Missing title or body
- **GIVEN** a valid branch
- **WHEN** opening is attempted without `--title` or without `--body-file`
- **THEN** it exits non-zero with a usage line and nothing is pushed

### Requirement: Dry run previews without remote changes
The script SHALL accept `--dry-run`, run every precondition and body check, print each `git push` and `gh` write command it would run (label create, pr create or pr edit) with its resolved label, and SHALL NOT push or call any `gh` write command.

#### Scenario: Dry run on a new branch
- **GIVEN** a clean feature branch with a `feat:` commit ahead of `main` and no open PR
- **WHEN** `open-pr.sh main --title t --body-file b --dry-run` runs
- **THEN** it exits 0, prints a `gh pr create … --label type:feat --assignee @me` line, the branch is not on the remote, and no `gh` write command was called

### Requirement: PR size stays within the limit
The system SHALL refuse to open or update the pull request, before any push or forge write, when the changed lines ahead of the base exceed 800 and the body has no `Oversize:` line with a reason. Lines in the planning folder, in lockfiles, in paths the repository marks `linguist-generated`, and in binary files SHALL NOT count.

#### Scenario: Oversized PR refused
- **GIVEN** a branch with 801 changed lines in source files ahead of base and a body without an `Oversize:` line
- **WHEN** the pull request is opened, with or without dry run
- **THEN** it exits non-zero naming 801 and the limit 800, nothing is pushed and no forge write runs

#### Scenario: Oversize reason lets it open
- **GIVEN** the same branch and a body with the line `Oversize: one schema migration`
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Oversize line without a reason refused
- **GIVEN** the same branch and a body whose `Oversize:` line has no text after the colon
- **WHEN** the pull request is opened
- **THEN** it exits non-zero and nothing is pushed

#### Scenario: PR at the limit opens
- **GIVEN** a branch with exactly 800 changed lines in source files and no `Oversize:` line
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Generated and plan files not counted
- **GIVEN** a branch with 100 changed source lines plus 1000 lines each in a planning-folder file, a `uv.lock`, a path marked `linguist-generated` in `.gitattributes`, and a binary file
- **WHEN** the pull request is opened without an `Oversize:` line
- **THEN** the PR is created

#### Scenario: Rewritten parent refused
- **GIVEN** a stacked branch over the limit whose parent branch was rewritten after the fork
- **WHEN** the pull request is opened against the parent
- **THEN** it is refused with a message to rebase onto the base first, and nothing is pushed

#### Scenario: Stacked PR counted against its parent
- **GIVEN** branch `b` with 500 changed lines on top of branch `a` with 500 changed lines, `a` on the remote
- **WHEN** the pull request for `b` is opened with base `a`
- **THEN** the PR is created against `a`

### Requirement: Unsquashed fixups refused
The system SHALL refuse, before any push or forge write and also in dry run, when a commit ahead of the base has a subject starting `fixup!`, `squash!` or `amend!`, naming that subject.

#### Scenario: Fixup commit refused
- **GIVEN** a branch ahead of base with commits `feat(a): b` and `fixup! feat(a): b`
- **WHEN** the pull request is opened, with or without dry run
- **THEN** it exits non-zero naming `fixup! feat(a): b`, nothing is pushed and no forge write runs

### Requirement: Ceiling markers refused
The system SHALL refuse, before any push or forge write and also in dry run, when a line the branch adds outside the planning folder holds a `ponytail:` marker right after a comment token, with or without blanks between the code and the token, naming the file. A mention of the marker inside an inline code span (a backtick run closed by the next run of the same length) or in a Markdown heading SHALL NOT be refused.

#### Scenario: Ponytail marker refused
- **GIVEN** a branch that adds the line `x = 1  # ponytail: one pass, page when slow` to `src/a.py`
- **WHEN** the pull request is opened, with or without dry run
- **THEN** it exits non-zero naming `src/a.py`, nothing is pushed and no forge write runs

#### Scenario: Marker mentioned in prose opens
- **GIVEN** a branch that adds a markdown line describing the marker inside a code span, such as ``Deliberate ceilings get a `# ponytail: <ceiling>` comment``
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Marker right after code refused
- **GIVEN** a branch that adds `x();//ponytail: one pass` or `x=1#ponytail: one pass` to `src/a.js`
- **WHEN** the pull request is opened in dry run
- **THEN** it exits non-zero naming `src/a.js`

#### Scenario: Marker inside a code span opens
- **GIVEN** a branch that adds a markdown line quoting ``x = 1  # ponytail: <ceiling>`` and ``y();//ponytail: z`` each in its own code span
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Marker inside a double-backtick span opens
- **GIVEN** a branch that adds a markdown line quoting ```` ``x = 1  # ponytail: a`b`` ```` in a double-backtick span holding a backtick
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Markdown heading naming the marker opens
- **GIVEN** a branch that adds the heading `## ponytail: markers` to a markdown file
- **WHEN** the pull request is opened
- **THEN** the PR is created

#### Scenario: Marker after a span or as a shell comment refused
- **GIVEN** a branch that adds ``x = 1  ``a`` # ponytail: one pass`` or `## ponytail: one pass` to `src/a.sh`
- **WHEN** the pull request is opened in dry run
- **THEN** it exits non-zero naming `src/a.sh`

### Requirement: Publish the approved revision
The helper SHALL require approved base and head commit IDs for writes, compare them against the fetched publication base and local head before writing, and push only the approved commit. Dry runs MAY omit the IDs.

#### Scenario: Publication range changed
- **GIVEN** approval for a verified range
- **WHEN** the fetched base or the local head has changed
- **THEN** the helper refuses before pushing or changing the pull request

### Requirement: Publish to one identified repository
The helper SHALL require a single push URL for `origin` and compare the live base in the target repository with the fetched base before writing. It SHALL select an existing pull request only when its head repository matches the push destination. For a user fork it SHALL explicitly name the fork owner when opening a pull request.

#### Scenario: Fetch and push repositories differ
- **GIVEN** `origin` fetches from a fork and pushes to the pull request's target repository
- **WHEN** the approved fetched base differs from the target's live base
- **THEN** the helper refuses before any label change, push or pull request write

#### Scenario: Another fork owns the same branch name
- **GIVEN** a user fork and an unrelated pull request from a different fork with the same branch name
- **WHEN** the approved base matches both the fork and its upstream
- **THEN** the helper opens the pull request from the user's fork and leaves the unrelated pull request unchanged

#### Scenario: Multiple push destinations
- **GIVEN** two push URLs configured for `origin`
- **WHEN** the helper checks the destination
- **THEN** it refuses before a push or forge write

### Requirement: Draft pull request on request
The helper SHALL open the pull request as a draft when asked to, and when asked for a draft SHALL refuse, before any push or forge write, a branch whose open pull request is no longer a draft.

#### Scenario: New pull request opened as a draft
- **GIVEN** a clean feature branch ahead of base with no open pull request
- **WHEN** the pull request is opened with the draft option, in a dry run and then for real
- **THEN** the dry run prints the create command with the draft flag, and the real run creates the pull request as a draft with the same label and assignee

#### Scenario: Draft update refused once marked ready
- **GIVEN** a branch whose open pull request a person has marked ready
- **WHEN** the pull request is opened again with the draft option
- **THEN** it exits non-zero naming the pull request, nothing is pushed and the pull request is unchanged
