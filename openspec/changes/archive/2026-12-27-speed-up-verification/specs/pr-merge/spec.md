## ADDED Requirements

### Requirement: Merge the approved revision
The helper SHALL require approved base and head commit IDs for writes, check the live base and pull request head before writing and send the approved head as a merge precondition. Dry runs MAY omit the IDs.

#### Scenario: Merge range changed
- **GIVEN** approval for a verified pull request
- **WHEN** either commit differs at the preflight check
- **THEN** the helper refuses before changing settings, merging or deleting branches

#### Scenario: Head replaced after preflight
- **GIVEN** a successful preflight
- **WHEN** the pull request head changes before the merge
- **THEN** the merge request requires the earlier approved head and the helper stops on refusal

### Requirement: Restrict automatic merge cleanup to the same repository
The helper SHALL require confirmation that the head and base belong to the same repository before any merge or cleanup write.

#### Scenario: Head repository differs or is unknown
- **GIVEN** a pull request from a fork or a response without a definite same-repository result
- **WHEN** automatic merge is requested
- **THEN** the helper refuses without merging, editing repository settings, retargeting children or deleting a branch

## MODIFIED Requirements

### Requirement: Stacked pull requests are retargeted first
The system SHALL, after the merge succeeded and before the head branch is deleted, move every open pull request whose base is the head branch onto the merged pull request's base, and SHALL print for each the command that rebases it past the merged head commit onto the fully qualified remote base, and the lease push of the rebased commit with a placeholder for its ID. A failed merge SHALL leave every child pull request untouched.

#### Scenario: Child PR retargeted
- **GIVEN** open pull request 5 from `feat/x` into `main` at head commit `abc123`, and open pull request 6 based on `feat/x`
- **WHEN** pull request 5 is merged
- **THEN** pull request 6 gets base `main` after the merge call and before the branch delete, and the output names pull request 6, `git rebase --onto refs/remotes/origin/main abc123` and a `git push --force-with-lease` of `<child-head-id>` to pull request 6's branch

#### Scenario: Failed merge leaves children untouched
- **GIVEN** open pull request 5 from `feat/x` whose merge call fails, and open pull request 6 based on `feat/x`
- **WHEN** it is merged
- **THEN** it exits non-zero, pull request 6 is not retargeted, no rebase step is printed and `feat/x` is not deleted
