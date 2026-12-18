# Design
## Context
E1 NOTICE:4-8 — "This product includes material derived from humanizer … Derived material: skills/writer/SKILL.md and skills/writer/references/patterns.md" — the only upstream credited; the MIT permission text follows once, at NOTICE:10-30.
E2 skills/writer/SKILL.md:7-8 — "> Derived from … `humanizer` v3.1.0 … See `NOTICE` at the repo root." — the header form a derived skill carries.
E3 skills/brainstorm/SKILL.md:25 — "Code is authoritative on current behavior and stands on one citation." — paraphrases Han `han-core/references/evidence-rule.md` Principle 2: "A single file path at a specific line number is not weakened by being a single citation"; the `Unverified: <what>, because <why>` line follows Han's adversarial-validator blind-spot rule.
E4 skills/brainstorm/SKILL.md:28 — "the user's stated need, a consumer or code path that breaks without it, or a measured problem. \"Might need later\", \"for flexibility\", \"when we scale\" do not count." — paraphrases Han `han-core/references/yagni-rule.md` Gate 1 categories 1, 3 and 5 and its named anti-patterns ("for future flexibility", "When we scale").
E5 skills/investigate/SKILL.md:24-30 — "alternative path producing the same symptom? / cited lines still current (`git log -1 -- path`)? / callers of whatever the fix touches (`rg`) / happy path only, or error path too? / Record as `V1..Vn`" — follows Han `han-core/agents/adversarial-validator.md` strategies 1 and 2 ("alternative code paths that could produce the same symptoms", "code snippets cited as evidence are current", "Search for callers of modified functions"), its Single-Path Verification anti-pattern and its `V#` items.
E6 skills/slop/SKILL.md:16-22,27 — "**Dead** — unused code/imports/exports, unreachable branches, stale flags, debug leftovers" … "pass-through wrappers … single-use helper layers" … "shadow on every surface, default blue/purple palette or heavy gradient … eyebrow + title + description stuffing, emoji badges, uniform 3/4-column card grid by reflex. Prompts, not bans" — follows oh-my-claudecode `skills/ai-slop-cleaner/SKILL.md` step 3 classes (Dead code, Duplication, Needless abstraction, Boundary violations) and its UI/Design Reviewer Checklist ("review prompts, not absolute bans"), with the safest-first pass order.
E7 Han and oh-my-claudecode LICENSE files — each one copyright line followed by the MIT permission text; NOTICE:27-29 copies the lines.
E8 skills/plan/SKILL.md:17 — "Do not plan inline — the point is one expensive pass in a throwaway context." — always dispatches, even when the session already runs on the planner's model.
E9 skills/plan/SKILL.md:18 — "if something is wrong, send the planner one follow-up via SendMessage" — assumes a dispatched planner.
E10 skills/plan/SKILL.md:19 — "Gate: show the change path + the planner's 3-line summary + … AskUserQuestion: approve / revise / drop." — summary printed before a dialog that covers chat output while it is open.
E11 skills/ship/SKILL.md:12-13 — "Show the change path + 3-line summary + requirement names + `## Open Questions`." then "**Pause.** AskUserQuestion: approve / revise / drop." — same gap.
E12 tests/guards.test.sh:197 — `has "$(rg '^5\. ' "$P/skills/plan/SKILL.md")" 'the PR split when group headings carry …'` — plan step 5 wording a reworded gate must keep.
E13 skills/execute/SKILL.md:44 — "Placeholder scan: `rg -n '…' <diff files>` plus bare skips … Conditional skips with a reason string … are fine." — whole files are scanned, so an old marker in a touched file blocks; bare skips are judged by eye.
E14 skills/execute/SKILL.md:5-7 — `allowed-tools: - Bash(${CLAUDE_SKILL_DIR}/../plan/scripts/validate-change.sh *) - Bash(git status --short --branch)` — where a read-only script is pre-approved.
E15 tests/guards.test.sh:249-263 — `declare -A READONLY=( … [execute]='Bash(${CLAUDE_SKILL_DIR}/../plan/scripts/validate-change.sh *)'` … `fail "$s: allowed-tools is not exactly: …"` — allowed-tools must equal this table plus load-time reads; each entry must appear in the body.
E16 skills/plan/scripts/common.sh:3-7 — `command -v rg … exit 127` … `root="$(git rev-parse --show-toplevel)"; cd "$root"` — shared guard and root move other scripts source; 127 is the missing-tool code (openspec/specs/change-scripts/spec.md:88-95).
E17 skills/review/scripts/review-md.sh:20,22 — `mapfile -d '' -t paths < <(…)` and `declare -A seen` — need Bash 4.4 (`mapfile -d`) and 4.0 (`declare -A`); macOS ships Bash 3.2 as `/bin/bash`.
E18 skills/review/scripts/review-md.test.sh:13-17 — `run() { … "$RULES" "$@" … }` — harness the shell-guard case joins.
E19 skills/map/scripts/check-map.sh:20 — `text="$(awk '/^[[:space:]]*```/{f=!f; next} !f' "$1" | sed 's/`[^`]*`//g')"` — toggles on any backtick fence line, ignores `~~~`, and a three-backtick line inside a four-backtick fence closes it early.
E20 skills/map/scripts/check-map.test.sh:85-87 — `newrepo "Valid map passes (code, root-absolute and file:line links)"` with a three-backtick fence — existing fence case that must still pass.
E21 skills/pr-ready/SKILL.md:29,32 — "No `ponytail:` marker survives" and "verify: `git log --oneline <base>..HEAD` shows no `fixup!` lines" — both rules are prose only.
E22 skills/pr-ready/scripts/open-pr.sh:33-35,70 — `tracked_clean || die …` then `subjects="$(git log --format=%s "$ref..HEAD")"` … `ensure_label "$kind"` — subjects already read; every refusal must sit above the first write at line 70.
E23 skills/pr-ready/scripts/open-pr.test.sh:46-61 — `case_()` branch per case with empty commits; `fails`, `refute_log`, `on_remote` — harness for the new refusals.
E24 skills/execute/SKILL.md:41 — "Deliberate ceilings get a `# ponytail: <ceiling>, <upgrade path>` comment." — the marker is a comment; the skill text itself names it inside a code span, which the marker check must not refuse.
E25 lefthook.yml:9,18, .github/workflows/ci.yml:36-44, AGENTS.md:6, README.md:114 — the four test lists a new harness joins.
E26 README.md:105,107,111 — open-pr, check-map and review-md script rows; skills/pr-ready/scripts/AGENTS.md:11 — open-pr row.
E28 skills/execute/scripts/placeholders.sh:31 — `lines="$(added | added_lines)"` — errexit is off inside the command substitution, so a failed `git diff` in `added` is masked by the untracked loop's status and the scan exits 0 with no output.
E29 SECURITY.md:24-29 — the deny list `.env`, `.env.*`, `secrets/**`, `*.sops*`, `keys.txt`, `auth.json`; the scan read those files' added lines into its output.
E30 skills/plan/scripts/common.sh `added_lines` — a `+++ ` header keeps git's trailing tab for a path with a space and the C quotes of a path with a quote; a hunk merged by `diff.interHunkContext` holds context lines the counter did not advance on.
E31 skills/map/scripts/check-map.sh:63,90 — `section Map <AGENTS.md` runs on the raw file, so a fenced `## ` heading ends the Map; the Parent comment is read from the raw file, fences included.
E32 skills/execute/scripts/commit-guard.sh:28,37 — `sed` splits the command on separators without quotes and `read -ra` splits words on spaces, so a heredoc body line `git commit` is read as a commit and `git -C "<dir with space>" commit` is missed.
E33 .github/workflows/ci.yml:6-7 — `pull_request: branches: [main]` — a stacked PR's base is its parent's branch, so it got no checks.
E34 skills/plan/SKILL.md:19 and skills/ship/SKILL.md:13 — revise is an option at both gates, but only ship says what it does.
E27 skills/plan/scripts/read-issue.sh:16,21 and skills/execute/scripts/commit-guard.sh:27 — `mapfile -t` and `declare -A` — the same Bash 4 dependency outside review-md.sh.

## Goals / Non-Goals
**Goals:**
- Credit every upstream the skills paraphrase, with header lines like the writer's.
- The user sees the plan summary inside the approval dialog.
- No fresh planner context where it buys nothing.
- Placeholder, shell, fence, fixup and marker guards enforced by scripts with tests.
**Non-Goals:**
- Placeholder scan inside `open-pr.sh` or pr-ready section 1 — reopen when a placeholder reaches a PR past execute step 8.
- Requiring a reason string on a conditional skip — reopen when a reasonless conditional skip hides a test.
- CommonMark's three-space fence indent limit and info-string rules in check-map — reopen when a 4-space indented code block with a fence-like line breaks a map.
- `squash!`/`amend!` handling beyond the refusal — autosquash already folds them.

## Decisions
- Header lines go after the frontmatter, in the writer's `> Derived from …` form (E2); NOTICE lists the three copyright lines above one shared MIT permission text instead of repeating it (E1, E7). Each copyright line is copied as its LICENSE writes it (E7).
- Approval preview holds the absolute change path (`git rev-parse --show-toplevel` + change path), and under WSL `\\wsl$\$WSL_DISTRO_NAME\` + the path with `/` turned to `\`; rejected preview → summary in chat, re-ask with the path in the description (E10, E11). Alternative of description-only lost: a description is one line.
- Inline when on Opus with no explorer needed, or small (≤ 3 files, no explorer); dispatch for Fable or an explorer-sized surface; unknown model counts below Opus (E8). An inline plan follows `agents/planner.md` and the same validate step; step 4's follow-up becomes "fix it yourself" (E9).
- `skills/execute/scripts/placeholders.sh <base>`: sources `common.sh` (E16), diffs the work tree against `git merge-base <base> HEAD` with `-U0` (commits plus uncommitted edits), adds each untracked file through `git diff --no-index -U0 /dev/null <f>` so one awk reads both, excludes `openspec/`, prints `path:line: text`, exits 1 on a hit, 2 on a bad base. Script over inline `rg` in the skill: testable, pre-approvable (E14, E15).
- Its patterns are written so the script's own lines do not match them (`TOD[O]`, `FIXM[E]`), and the test builds fixtures from split strings, so the branch that adds the scanner passes its own scan. `.only` narrows to `it|test|describe` so `React.Children.only(` passes. A JS skip is bare when its first argument is a string literal or empty; a decorator skip is bare unless it is `skipif`/`skipIf`/`skipUnless`.
- review-md.sh probes the features it uses (`mapfile -d '' … </dev/null` and `declare -A`) right after `set -euo pipefail`, exit 127 naming Bash 4.4 (E16, E17). A probe over `BASH_VERSINFO` because the test can switch a builtin off (`enable -n mapfile`) but cannot fake a read-only version variable.
- The same one-line probe goes into `common.sh` after the `rg` check, so `read-issue.sh` and every change script that sources it refuse the same way, and into `commit-guard.sh` after its `GIT_DIR` line (E27). The guard is a hook, so its 127 is a non-blocking error: the command runs and the user sees the message, as for any other guard fault.
- check-map.sh gets a bash `unfenced <file>` loop that remembers the opening fence's character and length (E19); any leading whitespace still opens a fence, as today, so list-indented fences keep working (E20).
- open-pr.sh refuses after `subjects` and before `ensure_label` (E22): a subject matching `^(fixup|squash|amend)! `, then a `+` line of `git diff -U0 "$ref...HEAD" -- . ':(exclude)openspec'` that matches `(^|[[:space:]])(#|//|--|/\*|<!--)[[:space:]]*ponytail:` on the line without its `+`. Comment-token anchoring keeps code-span mentions (E24) out.

- Review fixes (E28-E34): the scan writes the diff to a temp file and checks each git call, exit 2 naming it; the deny list becomes exclude pathspecs at any depth for both the tracked diff and the untracked list; both diffs pass `--inter-hunk-context=0` and the tracked one `--find-renames`; `added_lines` strips the trailing tab, decodes a C-quoted path and counts context lines. The marker check masks inline code spans, then looks for a comment token anywhere on the line. check-map runs `unfenced` before `section Map` and reads Parent comments from the unfenced text; the Coding standard compare keeps the raw text, byte for byte. The commit guard tokenizes with a quote-aware bash loop: words lose their quotes, `; & | ( )` and newlines end a command, heredoc bodies and comments are dropped, quoted runs are taken whole so a long string stays cheap, and an unterminated quote exits 0 as any other parse fault. CI drops the base-branch filter on `pull_request` and keeps `push` on main. Revise is defined once in plan step 5, and ship takes plan's gate as its pause without asking again. The guard also reads command substitutions as commands, a heredoc delimiter as one quoted word, and saves the directory at `(` to restore it at `)`; the marker check matches a code span by equal backtick runs and drops a Markdown file's heading hashes.

## Risks / Trade-offs
- The placeholder scan reads one line at a time: a skip call whose title sits on the next line is neither reported nor passed. The script header and execute step 8 say to check those by eye; guessing from the next line would misjudge conditional skips.
- An unstaged plain `mv` is a deleted file plus an untracked one, so the moved file is scanned whole; `git mv` keeps it a rename.
- The commit guard reads `$(…)` as its own subshell after the command holding it, so a `cd` inside it never moves the commit; backticks are still read as text, and `case` patterns with a bare `)` can close a subshell early.
- A Markdown heading line is not a comment, but the same `## ponytail:` line in any other file is; the check tells them apart by file extension only.
- Unverified: a 2.1.339+ Claude Code terminal rejecting option previews, because the only source is one blog post and the local client is 2.1.335; the rejected-preview fallback covers it either way.
- A trailing `# ponytail:` in a shell string literal would be refused; the comment-token rule accepts that.
- The placeholder scan's line numbers come from hunk headers; a renamed file reports its new path.
- PR 2 of this series also edits `NOTICE` and stacks on this branch, so the shared lines are written here once.

## Open Questions
None. Answered at approval: the probe also goes into `common.sh` and `commit-guard.sh`; the gate keeps trying the preview and falls back to chat on rejection, with no client detection.
