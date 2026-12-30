## MODIFIED Requirements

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
