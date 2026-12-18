## Purpose
The placeholder scan execute runs before review: it reads only the lines a branch adds, reports to-do markers, focused tests and unconditional skips as blockers, and lets conditional skips through.

## ADDED Requirements

### Requirement: Only added lines are scanned
The system SHALL report each placeholder on a line the branch adds against its merge base with the base ref, whether committed, uncommitted or in an untracked file, as `path:line: text`, and exit 1 when it reports any. Lines that already existed and lines in the planning folder SHALL NOT be reported. With no hit it SHALL print nothing and exit 0.

#### Scenario: Old placeholder in a touched file ignored
- **GIVEN** a file whose base version holds a to-do marker, and a branch that adds a plain line to it
- **WHEN** the branch is scanned
- **THEN** it prints nothing and exits 0

#### Scenario: Added placeholder reported
- **GIVEN** a branch commit that adds a to-do marker on line 3 of `src/a.js`
- **WHEN** the branch is scanned
- **THEN** it prints `src/a.js:3:` followed by that line and exits 1

#### Scenario: Uncommitted and untracked work scanned
- **GIVEN** an uncommitted edit adding a focused test to a tracked file, and an untracked file holding a to-do marker
- **WHEN** the branch is scanned
- **THEN** both lines are reported and it exits 1

#### Scenario: Planning folder not scanned
- **GIVEN** a branch that adds a to-do marker only under `openspec/`
- **WHEN** the branch is scanned
- **THEN** it prints nothing and exits 0

#### Scenario: Unknown base refused
- **GIVEN** a repository without the ref `origin/nope`
- **WHEN** the branch is scanned against `origin/nope`
- **THEN** it exits 2 and stderr names `origin/nope`

### Requirement: Conditional skips pass
The system SHALL report a skip that takes no condition (a test-runner skip whose first argument is a title or nothing, an imperative pytest skip, a bare skip decorator) and a focused test, and SHALL NOT report a skip that takes a condition.

#### Scenario: Bare skip reported
- **GIVEN** added lines `test.skip('slow', fn)`, `pytest.skip("later")` and `@pytest.mark.skip(reason="x")`
- **WHEN** the branch is scanned
- **THEN** all three are reported

#### Scenario: Conditional skip passes
- **GIVEN** added lines `test.skip(isWindows, 'no symlinks')`, `@pytest.mark.skipif(sys.platform == "win32", reason="x")` and `React.Children.only(c)`
- **WHEN** the branch is scanned
- **THEN** it prints nothing and exits 0
