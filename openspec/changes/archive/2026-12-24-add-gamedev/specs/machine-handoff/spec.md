## ADDED Requirements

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
