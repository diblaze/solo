# placeholder-scan Specification

## Purpose

The placeholder scan execute runs before review: it reads only the lines a branch adds, reports to-do markers, focused tests and unconditional skips as blockers, and lets conditional skips through.

## Requirements

### Requirement: Only added lines are scanned
The system SHALL report each placeholder on a line the branch adds against its merge base with the base ref, whether committed, uncommitted or in an untracked file, as `path:line: text`, and exit 1 when it reports any. Lines that already existed, lines a rename carried over and lines in the planning folder SHALL NOT be reported. With no hit it SHALL print nothing and exit 0.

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

#### Scenario: Renamed file scanned for its changes only
- **GIVEN** a base file holding a to-do marker, renamed with `git mv` and committed, in a repository with `diff.renames` set to false
- **WHEN** the branch is scanned
- **THEN** it prints nothing and exits 0; the same file moved again with a plain `mv` and not staged is a new file, and its marker is reported

#### Scenario: Unknown base refused
- **GIVEN** a repository without the ref `origin/nope`
- **WHEN** the branch is scanned against `origin/nope`
- **THEN** it exits 2 and stderr names `origin/nope`

### Requirement: Secret files not scanned
The system SHALL NOT read the added lines of the secret files the recommended deny list names (`.env`, `.env.*`, `secrets/`, `*.sops*`, `keys.txt`, `auth.json`), at any depth, tracked or untracked.

#### Scenario: Protected files not scanned
- **GIVEN** to-do markers added in a committed `secrets/x.txt` and `app/keys.txt`, in untracked `.env`, `app/.env.local`, `auth.json` and `k.sops.yaml`, and in an untracked `src/a.js`
- **WHEN** the branch is scanned
- **THEN** only `src/a.js:1:` is reported

### Requirement: Reported location matches the tree
The system SHALL report a hit with its path as named in the tree, spaces and quotes kept, and its line number in the new file, whatever the user's diff settings.

#### Scenario: Merged hunks numbered right
- **GIVEN** a repository with `diff.interHunkContext` set to 5 and a commit that adds a line at line 2 and a to-do marker at line 5 of `src/a.js`
- **WHEN** the branch is scanned
- **THEN** it prints `src/a.js:5:` followed by the marker line

#### Scenario: Paths with a space or a quote reported as named
- **GIVEN** to-do markers added on line 1 of committed `src/a b.js` and `src/q"x.js` and of untracked `n w.js`
- **WHEN** the branch is scanned
- **THEN** it reports `src/a b.js:1:`, `src/q"x.js:1:` and `n w.js:1:`

### Requirement: Failed git call never passes
The system SHALL exit 2 with a message naming the failed git call, and print no hit, when reading the tracked changes, listing the untracked files or reading an untracked file fails.

#### Scenario: Git failure refused
- **GIVEN** a branch that adds a to-do marker, and a git configuration on which every diff fails
- **WHEN** the branch is scanned, with and without an untracked file
- **THEN** it exits 2, stdout is empty and stderr names git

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
