## MODIFIED Requirements

### Requirement: Machines stay under the user's control
The system SHALL pass work between machines only as text the user copies, and SHALL NOT connect to, probe, configure or install anything on another machine. In an autopilot run it MAY start, on the published revision, only the build runner and the named remote check that the user's policy lists for the repository, and SHALL send no implementation work that way.

#### Scenario: Missing tool reported
- **GIVEN** a receiving machine that lacks a tool the turn needs
- **WHEN** the turn starts
- **THEN** the missing tool is reported back and nothing is installed

#### Scenario: Work for another machine pauses autopilot
- **GIVEN** an autopilot run whose next open task group belongs to another machine
- **WHEN** the run reaches that group
- **THEN** it pauses naming the group and the machine, starts no agent session elsewhere and writes no handoff prompt
