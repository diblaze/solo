---
name: execute
description: Implements an approved OpenSpec change (openspec/changes/[slug]/) on a branch task by task, runs the check, then chains slop pass → solo:review → atomic conventional commits (one per task group), and marks the change done. Gate 2 of plan → execute → review. Refuses a change whose Status is not approved. Does not open the PR — use solo:pr-ready.
argument-hint: <change slug or path>
allowed-tools:
  - Bash(${CLAUDE_SKILL_DIR}/../plan/scripts/validate-change.sh *)
  - Bash(${CLAUDE_SKILL_DIR}/scripts/placeholders.sh *)
  - Bash(git status --short --branch)
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: 'bash "${CLAUDE_PLUGIN_ROOT}/skills/execute/scripts/commit-guard.sh"'
---

# Execute

Branch state at load:

!`git status --short --branch || true`

1. Read the change: `proposal.md`, every `specs/**/spec.md`, `design.md`, `tasks.md`. `Status: approved` in `proposal.md` required; otherwise stop and say so. The delta specs are the contract; tasks are the route.
2. Check cwd and the branch state above (a `fatal:` line there means the session is not in a work tree: move into the change's worktree first; after a resume or compaction, re-run `git status --short --branch`) — right repo, right branch, clean tree or known state. On `main`/`master` → branch first: `git switch -c <type>/<slug>`. Group headings tagged `(PR n, ~N lines)` → a stack. One invocation builds one PR: the first PR whose groups have unticked boxes, on its own branch. PR 1 on `<type>/<slug>`, PR n on `<type>/<slug>-<n>` based on PR n-1's branch (`git switch -c <type>/<slug>-<n> <PR n-1's branch>`, or a new worktree on it where the repo keeps one per branch). Steps 4–10 then cover only that PR's groups. `<base>` in steps 7–11: the repo's base branch for PR 1 or an unstacked change, PR n-1's branch for PR n. A hook refuses a commit on main/master that carries an approved change folder with code. Always; gates apply to every non-one-liner.
3. Read the repo's `AGENTS.md` `## Coding standard` if present — runner, package manager, style rules. None → lockfile is law (`uv.lock`→uv, `pnpm-lock.yaml`→pnpm, `yarn.lock`→yarn, `package-lock.json`→npm, `go.mod`→go, `pubspec.yaml`→flutter). Never mix managers.
4. Work `tasks.md` top to bottom, exactly. Tick each box (`- [x]`) the moment its verification passes, not in a batch at the end. A test task comes before the code it proves: write it, watch it fail, then make it pass. Mid-way discovery that changes behavior → update the delta spec and tasks first (`${CLAUDE_SKILL_DIR}/../plan/scripts/validate-change.sh <slug>` still exits 0), then continue; say what changed. A discovery that changes a requirement's meaning → stop and ask.

   Route each group before starting it:

   | work | goes to |
   |---|---|
   | read-only lookup that would flood context (callers across a big repo, log grep) | `solo:explorer` (haiku) |
   | a group that is bounded and fully specified (target paths, scenario or test, verification command), has no judgment calls left, and is not finishable in a handful of tool calls | `solo:implementer`: sonnet at medium effort by default; `effort: "high"` when the group changes how existing code behaves; `model: "opus", effort: "high"` when the group is heavy (many files, tricky logic) but still fully specified; in OpenCode those raises are the agents `solo/implementer-hard` and `solo/implementer-opus` |
   | everything else: ambiguous, cross-cutting, auth/money/data-loss paths, integration; and every verification, tick, slop pass, review dispatch, commit, set-status | main thread (opus), which writes code too |

   Fable only after the user approves it: the request asks to run on Fable, or AskUserQuestion gets a yes; then dispatch `solo:implementer` with `model: "fable"` (in OpenCode the agent `solo/implementer-fable`). No yes, no Fable. In OpenCode a raised or larger-tier copy that is not installed → say so and use the usual agent. One group at a time, in this tree:
   1. Index must be empty (`git diff --cached --quiet`); something staged → stop and ask. Group has a test task → write the test yourself and watch it fail. Record `git status --porcelain`, then `git add -u && git add -- <the group's allowed paths that exist> <test files you wrote for this group> openspec/changes/<slug>/`, so every tracked edit and your own new files are staged and the implementer's edits are the only unstaged changes; untracked files outside those paths (a stray secrets file) stay unstaged.
   2. Dispatch `solo:implementer` with: the group's tasks verbatim, the scenarios they prove, the design E# lines naming the paths, the `## Coding standard`, the verification command, and the allowed-path list.
   3. On return, read `git diff` and `git status --short` and compare them with the recorded status (its edits only; anything new outside the allowed paths is a defect), run the verification yourself, tick, then `git reset -q` to unstage.

   `blocked`, a spec mismatch, or a failed verification → `git reset -q`, then do the group inline; never re-dispatch with a looser spec.
5. Ponytail rules stay on: shortest diff that is correct, reuse over write, no unrequested abstractions. Deliberate ceilings get a `# ponytail: <ceiling>, <upgrade path>` comment. Framework/API questions → Context7, not memory.
6. Run the last task group (the check). Change has none → derive it: Makefile/justfile target → `package.json` `check`/`test` script → `[tool.pytest]` → `go test ./...`; write it back into `tasks.md`. It must pass. In a stack before its last PR, run the check's command but leave its boxes unticked: the Check group belongs to the last PR.
7. Slop pass on your own diff: `/solo:slop` (scope defaults to `git diff --name-only <base>...HEAD`). The check stays green after every pass.
8. Placeholder scan: `${CLAUDE_SKILL_DIR}/scripts/placeholders.sh <base>`. It reads only the lines the branch adds (commits, uncommitted edits, untracked files; `openspec/` and secret files (`.env`, `.env.*`, `secrets/`, `*.sops*`, `keys.txt`, `auth.json`) left out) and prints each to-do or not-implemented marker, focused test and skip without a condition as `path:line: text`. Any line it prints is a blocker. A skip that takes a condition passes. Exit 2 → a git call failed and nothing was scanned: stop and show its stderr. It reads one line at a time, so a skip call split over lines (title on the next line) is not classified: check those in the diff by eye. An unstaged plain `mv` counts as a new file and is scanned whole; `git mv` it.
9. Invoke `/solo:review <base>`. It reports `no review ran` → stop before any commit: show that line and ask the user with AskUserQuestion (retry the review, or how to go on). Else fix every CRIT/WARN; delete or justify every CUT. Re-run the check.
10. Commit — **atomic, logically grouped, always.** Never one commit for a whole plan, never one commit per layer. One commit per **feature slice** — the task groups in `tasks.md` are the slices: a capability that works end to end, carrying its backend, UI, tests and the docs for that slice (e.g. "settings + their dialog tab", "the job + its API + dashboard", "webhook follow-up", "undo script"). Order slices by dependency; a refactor or dependency bump nothing user-visible depends on alone may stand as its own commit, otherwise it rides with the slice that needs it. Split a shared file (tests, docs, generated files) across slices so each commit holds only its slice. Every commit must pass lint + the check **on its own** — verify each before reporting with `${CLAUDE_SKILL_DIR}/../plan/scripts/verify-commits.sh <base> -- bash -c '<install deps> && <check>'`: it runs the check at every commit in a throwaway worktree and names the first failing one. The check is a single argv after `--`: a bare `&&` would split in your own shell and run the rest in your tree, and the fresh worktree has none of your ignored files (installed deps), so install them inside the `bash -c`. Never `git rebase --exec`: it exports `GIT_DIR` in a linked worktree, and a test that makes its own repo then writes to yours. A fix found later is folded into the commit that introduced the code (`git commit --fixup <sha>` + autosquash), never stacked. Message: caveman-terse conventional commit, `type(scope): subject` ≤50 chars, imperative, English; body only when the why is not obvious, one line per reason. The change folder itself rides in the first commit. `Refs owner/repo#n` (from the `Issue:` line in `proposal.md`) on the last slice commit; `Closes owner/repo#n` goes on the spec-fold commit `/solo:pr-ready` adds. Scope = the area the commit touches.
11. Last PR of a stack, or no stack: `${CLAUDE_SKILL_DIR}/../plan/scripts/set-status.sh <slug> done` — it refuses while any box in `tasks.md` is unticked. An unticked box means not done: finish it or say why it cannot be. Commit the status change into the last slice commit. Report: branch, the commit list (`git log --oneline <base>..HEAD`), per-commit check result, changed files, review findings fixed/left. Next gate is `/solo:pr-ready <base>`, which folds the delta specs into `openspec/specs/`.
   Stack, PR n before the last: stop after PR n's commits — no `set-status.sh`, no fold; both ride in the last PR. Report as above. Execute never runs `/solo:pr-ready` itself: its caller (the user or `/solo:ship`) runs `/solo:pr-ready <base>` for PR n, then `/solo:execute <slug>` for PR n+1, so review fixes land before the next branch forks. After any later rewrite of PR n-1's branch (review fixups, autosquash, force-push), rebase PR n onto it before PR n's `/solo:pr-ready` (`git rebase --onto <PR n-1's branch> <PR n-1's old tip>`); open-pr.sh refuses an over-limit PR that is not based on its base.
