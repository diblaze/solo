## ADDED Requirements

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
