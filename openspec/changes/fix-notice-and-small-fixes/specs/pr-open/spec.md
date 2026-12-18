## ADDED Requirements

### Requirement: Unsquashed fixups refused
The system SHALL refuse, before any push or forge write and also in dry run, when a commit ahead of the base has a subject starting `fixup!`, `squash!` or `amend!`, naming that subject.

#### Scenario: Fixup commit refused
- **GIVEN** a branch ahead of base with commits `feat(a): b` and `fixup! feat(a): b`
- **WHEN** the pull request is opened, with or without dry run
- **THEN** it exits non-zero naming `fixup! feat(a): b`, nothing is pushed and no forge write runs

### Requirement: Ceiling markers refused
The system SHALL refuse, before any push or forge write and also in dry run, when a line the branch adds outside the planning folder holds a `ponytail:` marker right after a comment token, naming the file. A mention of the marker inside other text, such as a code span, SHALL NOT be refused.

#### Scenario: Ponytail marker refused
- **GIVEN** a branch that adds the line `x = 1  # ponytail: one pass, page when slow` to `src/a.py`
- **WHEN** the pull request is opened, with or without dry run
- **THEN** it exits non-zero naming `src/a.py`, nothing is pushed and no forge write runs

#### Scenario: Marker mentioned in prose opens
- **GIVEN** a branch that adds a markdown line describing the marker inside a code span, such as ``Deliberate ceilings get a `# ponytail: <ceiling>` comment``
- **WHEN** the pull request is opened
- **THEN** the PR is created
