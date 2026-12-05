# pr-stack Specification

## Purpose

Keeping pull requests reviewable: a change estimated above the PR size limit is planned as a stack of pull requests, each built on its own branch on top of the previous one, with the spec fold in the last.

## Requirements

### Requirement: Large change planned as a stack
The system SHALL, when a planned change is estimated above 800 changed lines, assign every task group to a numbered pull request of roughly 500 to 800 lines and show that split at the approval gate.

#### Scenario: Large change planned as a stack
- **GIVEN** a request whose estimated diff is above 800 changed lines
- **WHEN** it is planned
- **THEN** every task group heading names its pull request number and estimated lines, and the approval gate shows the split

### Requirement: Each stacked PR has its own branch
The system SHALL build the task groups of pull request n on a new branch based on the branch of pull request n-1, and SHALL let pull request n-1 go through the pre-PR gate before pull request n starts.

#### Scenario: Next PR branches from the previous
- **GIVEN** an approved change planned as pull requests 1 and 2, with pull request 1's groups committed
- **WHEN** execution reaches pull request 2's first group
- **THEN** pull request 1 goes through the pre-PR gate with the base branch, and pull request 2's groups are committed on a new branch based on pull request 1's branch

### Requirement: Spec fold rides in the last PR
The system SHALL fold the change's delta specs, and close the change's issue, only in the last pull request of a stack; earlier pull requests open without the fold and name their place in the stack.

#### Scenario: Earlier PR opens without the fold
- **GIVEN** pull request 1 of a 2-PR stack with its groups ticked and later groups unticked
- **WHEN** the pre-PR gate runs on it
- **THEN** the specs are not folded, the body says part 1 of 2 and carries no `Closes`

#### Scenario: Last PR folds the specs
- **GIVEN** the last pull request of a stack with every task ticked and the change marked done
- **WHEN** the pre-PR gate runs on it
- **THEN** the specs are folded in that pull request and its body carries the issue's `Closes`
