# editor-evidence Specification

## Purpose

Which models edited the code on a branch in OpenCode: how each edit is attributed from session evidence, where that record lives, and when an edit counts as made by an unknown model.

## Requirements

### Requirement: Edits attributed to the models that made them
The system SHALL, in OpenCode, attribute changed content to every model that ran an edit-capable tool call in the editing session since the previous record, read from that session's turns and not from its currently selected model.

#### Scenario: Delegated edits recorded
- **GIVEN** a Claude session that dispatched an implementer which edited a file on a GPT model
- **WHEN** the implementer's session is recorded
- **THEN** the file is attributed to that GPT model and not to the Claude session

#### Scenario: Inline edits recorded
- **GIVEN** a session that edited a file itself
- **WHEN** the session is recorded
- **THEN** the file is attributed to the model of the editing turn

#### Scenario: Fallback edits recorded for both
- **GIVEN** a GPT implementer that left a partial edit and returned blocked, and a Claude session that finished the file inline
- **WHEN** each session is recorded after its own edits
- **THEN** the file is attributed to both models

#### Scenario: Model switched between edit turns
- **GIVEN** a session that edited on a GPT model and then on a Claude model since the previous record
- **WHEN** the session is recorded
- **THEN** the content is attributed to both models

### Requirement: Unattributed content is unknown
The system SHALL attribute changed content to an unknown model when no record matches it or its session evidence is missing, incomplete or shows no edit-capable call. A rename SHALL retain earlier contributors. A damaged record or an unsettled delegation SHALL prevent a claim of independent review. Recording and review SHALL use the same upstream base when available.

#### Scenario: Earlier edits unknown on resume
- **GIVEN** a branch with a commit nobody recorded, and a recorded file that was changed again afterwards without a record
- **WHEN** a skill starts or resumes editing on that branch
- **THEN** both files are attributed to an unknown model before the first new edit

#### Scenario: Session evidence unavailable
- **GIVEN** a session lookup that fails, breaks off between pages or lists no edit-capable call
- **WHEN** that session is recorded
- **THEN** the content is attributed to an unknown model, and the reason is printed

### Requirement: Evidence stays with the local repository
The system SHALL keep the evidence per branch in the local repository, outside the tracked and untracked files, so that it survives a commit, a history rewrite that keeps the content, and a resumed session.

#### Scenario: Evidence survives commit and resume
- **GIVEN** a recorded edit
- **WHEN** it is committed, folded into an earlier commit and read from a new session
- **THEN** it is still attributed to the same model, and the working tree shows no evidence file

### Requirement: Plan files are not counted
The system SHALL leave the OpenSpec change files out of the evidence and report no counted edits when only those files changed. Protected paths count as unknown; `.env.example` and `.env.local.example` templates can be recorded.

#### Scenario: Plan files not counted
- **GIVEN** a branch whose change folder was written on Claude and whose code was written on GPT
- **WHEN** the editors are listed
- **THEN** only the GPT model is listed

### Requirement: Bad evidence input refused
The system SHALL refuse an unknown operation, an invalid session ID, an unknown base or a detached checkout with a non-zero exit, before any session lookup or write.

#### Scenario: Bad evidence input refused
- **GIVEN** a repository
- **WHEN** a record names session `../x`, an unknown base or an unknown operation, or runs on a detached checkout
- **THEN** each exits non-zero naming the problem, with no session lookup and no evidence written

### Requirement: Every editing skill records in OpenCode only
The system SHALL have each skill that edits code settle earlier edits before its first edit and record each editing session after its edits in OpenCode, and record nothing in Claude Code.

#### Scenario: Editing skills record their edits
- **GIVEN** the execute, slop, review, pr-ready, comments, tdd, refactor and map skills
- **WHEN** one of them edits in OpenCode
- **THEN** its steps settle earlier edits first and record the session that edited, the child's for delegated work

#### Scenario: Claude Code records nothing
- **GIVEN** a Claude Code session
- **WHEN** one of those skills edits
- **THEN** its steps call for no record
