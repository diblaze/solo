## ADDED Requirements

### Requirement: Fenced examples are not checked
The system SHALL skip links inside a fenced code block, where a fence opens on a line whose first non-blank characters are three or more backticks or tildes, and closes only on a line of the same character at least as long with nothing else on it, or at the end of the file. Links outside every fence SHALL be checked.

#### Scenario: Tilde fence skipped
- **GIVEN** an `AGENTS.md` with a link to a missing path between two `~~~` lines
- **WHEN** the map is checked
- **THEN** the check exits 0

#### Scenario: Longer fence holds a shorter one
- **GIVEN** an `AGENTS.md` with a four-backtick fence holding a three-backtick line, then a link to a missing path, then the four-backtick close
- **WHEN** the map is checked
- **THEN** the check exits 0

#### Scenario: Link after a closed fence checked
- **GIVEN** an `AGENTS.md` with a closed tilde fence followed by a link to a missing path
- **WHEN** the map is checked
- **THEN** the check exits non-zero and names the link
