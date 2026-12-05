## ADDED Requirements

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
