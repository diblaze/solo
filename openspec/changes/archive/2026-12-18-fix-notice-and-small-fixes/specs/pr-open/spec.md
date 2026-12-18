## ADDED Requirements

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
