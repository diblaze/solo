# Design

## Context
- E1 `skills/review/SKILL.md:13` — "the review goes to the other model family than the session's model ID as the system prompt states it" — the defect: the session, not the editor, decides.
- E2 `skills/execute/SKILL.md:33` — "`solo:implementer`: sonnet at medium effort by default" — the tier's model comes from the user's models file, so the implementer can be on either family.
- E3 `skills/execute/SKILL.md:41` — "`git reset -q`, then do the group inline" — a fallback leaves two editors. Other edits: slop `:44`, review fixes `:46`.
- E4 `skills/tdd/SKILL.md:28`, `skills/refactor/SKILL.md:31`, `skills/map/SKILL.md:31` — "may go to `solo:implementer`" — the other delegating skills. `skills/comments/SKILL.md` step 4, `skills/slop/SKILL.md` section 3 and `skills/pr-ready/SKILL.md:29` edit inline.
- E5 `skills/review/SKILL.md:16`, `skills/execute/SKILL.md:46`, `skills/pr-ready/SKILL.md:29`, `skills/ship/SKILL.md:19` — "no review ran" — the only stop line callers know today.
- E6 `opencode/install.sh:133` — "family_of()" — a `<family>.<tier>` models file line wins, else the ID without its provider. A model ID can be a bare alias such as `opus`, which only that line classifies.
- E7 `opencode/install.sh:149` — "Runs on ${3%%#*}${5:+, $5 family}." — each installed agent names its model and family.
- E8 `skills/review/scripts/review-md.sh:22` — "diff -z --name-only "$mb"; git -C "$top" ls-files -z --others --exclude-standard" — the changed-path set to reuse. `skills/execute/scripts/placeholders.sh:33` — "scope=(. ':(exclude)openspec')".
- E9 `opencode/install.sh:55` and `:193` — skill scripts are installed with their paths rewritten and `*.test.sh` removed, so a new script needs no installer change.
- E10 OpenCode 2.6.7, observed with `opencode api get`: `/api/session/<id>` gives `.data.model`, `.parentID`, `.outcome` (null while running). `/api/session/<id>/message?type=assistant` gives per turn `.model.{providerID,id,variant}` and `.content[]` tool calls with `.name`, `.state.status`, `.time.completed`, paged by `.cursor.next`. A failed lookup exits 1. Shell calls get `OPENCODE_SESSION_ID`.
- E11 `agents/reviewer.md` Output — "say `No findings.` and still emit Checked" — what a completed review must contain.
- E12 `tests/guards.test.sh:522` and `:547` — guard cases that pin the old session-based text and must change with it.

## Goals / Non-Goals
**Goals:**
- One script decides; the skill text only calls it and asks the user.
- Every gap in the evidence ends in a question, never in a claim of independence.

**Non-Goals:**
- More families than Claude and GPT (they count as unknown) — reopen when the installer builds a third copy.
- Recording in docs, adr, standard, writer or edits outside a skill; they show up as unknown and ask — reopen when that question becomes routine.
- pr-ready's small-fix lane, which dispatches no reviewer — reopen when the lane gets one.
- Sharing evidence between clones; a fresh clone asks — reopen when reviews run on another machine than the edits.

## Decisions
- One script, `skills/review/scripts/editors.sh`, with `record <base> <session|unknown>`, `route <base> [--hard] [--failed <agent>]` and `verify <base> <reviewer-session> <expected-agent>`. Prose rules alone lost: they cannot be tested (E1, E12).
- `record` attributes every changed path (E8, without `openspec/`) whose current blob has no record yet, then stores a time mark. `record <base> unknown` before the first edit settles older content, so whatever is new afterwards belongs to the next recorded session. Passing path lists lost: agents forget paths.
- Editors are the models of turns with a finished `edit`, `write`, `patch`, `shell` or `execute` call that did not complete before the mark (E10). `.data.model` lost: it is a mutable selection and hides a switch. Shell counts because it can edit; the worst case is a needless question.
- Evidence is JSON lines in the git common directory, keyed by branch, path and blob. It survives commits, autosquash and worktree removal and never reaches a commit. The change folder lost: ad hoc reviews have none, and it is published.
- `openspec/` is left out, as in the size and placeholder checks (E8); otherwise the planner's family would make nearly every change mixed.
- Family of a session model: any `<family>.<tier>` line naming it, else the ID (E6). Family of a reviewer being picked: its description (E7).
- Pick: one known family → the other family's copy; both → both reviewers after disclosing overlap and asking; unknown only → the default reviewer; one family plus unknown → the other family's copy, still not independent. `--hard` selects the `-hard` copies. Deduplicate identical fallbacks, report unavailable families and verify each child.
- The review skill asks, since every caller goes through it (E5). It reports `not independent: <why> (approved)`. Execute, pr-ready and ship stop on that line without `(approved)`.
- `verify` checks the expected agent, including overrides. Every reviewer must return findings or explicitly report none. Solo agents must also include `Checked:`.

## Risks / Trade-offs
- The message API is not a documented contract for this use → any unexpected shape yields unknown and a question.
- A skipped `record` step puts edits under the next recorded session → guard tests pin the order (settle, own test edits, child, inline); `route` still reports content with no record.
- Rebasing onto a base that changed the same file changes its blob → unknown, one extra question.

## Open Questions
None.
