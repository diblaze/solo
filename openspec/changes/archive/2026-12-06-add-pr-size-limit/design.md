# Design
## Context
E1 skills/pr-ready/SKILL.md:46 — "More than about five slices → stacked PRs instead of one: a branch per group of slices, each based on the previous one (pass the previous branch as `<base>`)" — the only split rule; counts slices, not lines, so a 3-slice ~3 000-line PR passed.
E2 skills/pr-ready/scripts/open-pr.sh:28-30 — `ref="origin/$base"` … `tracked_clean || die "working tree not clean"` — base ref and clean tree known before any write; the size check goes right after.
E3 skills/pr-ready/scripts/open-pr.sh:38-44 — Closes check loop, then `ensure_label "$kind"` — first write is `ensure_label`; every refusal must sit above line 44.
E4 skills/plan/scripts/common.sh:19 — `write() { if [ -n "${dry:-}" ]; then printf '%q ' "$@"` — checks before writes run in dry run too.
E5 skills/pr-ready/scripts/fold.sh:19-23 — `rg -n '^\s*- \[ ?\]' "$dir/tasks.md"` … `rg -q '^Status: done$'` — fold refuses while any task is unticked, so it can only run in the last PR of a stack.
E6 skills/pr-ready/scripts/open-pr.sh:42 — `done < <(git diff --name-only --diff-filter=A "$ref...HEAD" -- 'openspec/changes/archive/*/proposal.md')` — Closes is only demanded when the branch adds the archive, i.e. only in the fold PR; no script change needed for earlier PRs.
E7 openspec/specs/pr-merge/spec.md:26-27 — "move every open pull request whose base is the head branch onto the merged pull request's base" — merging a stack already works.
E8 agents/planner.md:88 — "One group per feature slice in dependency order — each group becomes one commit." — where the PR tag on group headings is defined.
E9 skills/plan/SKILL.md:19 — "Gate: show the change path + the planner's 3-line summary + the requirement names per capability + `## Open Questions`." — gate must also show the split.
E10 skills/execute/SKILL.md:23 — "On `main`/`master` → branch first: `git switch -c <type>/<slug>`." — one branch per change today.
E11 skills/execute/SKILL.md:47 — "`${CLAUDE_SKILL_DIR}/../plan/scripts/set-status.sh <slug> done` — it refuses while any box in `tasks.md` is unticked." — done only after the last PR's groups.
E12 skills/ship/SKILL.md:14,19 — "Then `/solo:execute <slug>`." / "`/solo:pr-ready <base>`" — runs each gate once.
E13 tests/guards.test.sh:21-29 — `case="Push and PR open ask first"` … `s5="$(section "$pr" 5 6)"` — skill-text guards are named after spec scenarios.
E14 skills/pr-ready/scripts/open-pr.test.sh:46-55 — `case_()` fresh branch per case with empty commits; `fails`/`run` helpers — reused for size cases.
E15 README.md:105,132 — open-pr row; "More than about five slices become stacked PRs" — docs to update.
E16 skills/pr-ready/scripts/AGENTS.md:11 — open-pr.sh row — docs to update.
E17 lefthook.yml:17-18 — pre-push runs shellcheck and every harness — the final check.

## Goals / Non-Goals
**Goals:**
- Mechanical 800-line ceiling at PR open, with a written escape hatch.
- Plans above 800 lines arrive pre-split; execute and pr-ready handle one PR at a time.
**Non-Goals:**
- Per-repo limit or config key — reopen when a repo needs a different number.
- Refusing PRs under 500 lines — the request says small is fine.
- Validator check of `(PR n, …)` tags — reopen when a malformed tag reaches execute.
- A standalone size script for plan/execute — reopen when execute needs to measure mid-stack instead of following the plan's tags.

## Decisions
- Count = `git -c core.quotePath=false diff --numstat -z -M <ref>...HEAD -- . ':(exclude)openspec'` (NUL records, so quoted and renamed paths are read exactly; a rename counts under its new path), adds + deletes per file; skip binary (`-`), lockfile basenames (one fixed `rg` regex: uv.lock, poetry.lock, Cargo.lock, go.sum, package-lock.json, npm-shrinkwrap.json, yarn.lock, pnpm-lock.yaml, bun.lock, bun.lockb, composer.lock, Gemfile.lock, pubspec.lock), and paths where `git check-attr linguist-generated` is `set` or `true`. Why: `.gitattributes linguist-generated` is native git and GitHub already collapses those diffs, so no new config format; lockfiles need no repo setup. Lost: an AGENTS.md "generated paths" line (new format to parse, per repo). All of `openspec/` is excluded, not just `changes/`: the fold's `openspec/specs/` diff repeats the delta specs. E2. Attributes are read from the commit (`git check-attr --source HEAD`, git 2.40+), so an untracked `.gitattributes` cannot exempt files. When the count is over the limit and the branch is not based on its base, the refusal says to rebase first, because a rewritten parent PR would otherwise read as an oversized PR.
- Refuse, not warn. The slice rule was advisory and never fired (E1); a warning in a dry run gets read past. Escape hatch is an `Oversize: <reason>` line in the body, not a flag: the reason lands where reviewers read it, and no new option is needed. Refusal sits before `ensure_label`, so dry run refuses too. E3, E4.
- Plan notation: only when the estimate exceeds 800, every group heading ends `(PR n, ~N lines)`; the Check group carries the last PR's number. No tag = one PR. E8.
- Execute: PR 1 on `<type>/<slug>`, PR n on `<type>/<slug>-<n>` based on PR n-1's branch (a new worktree where the repo keeps one per branch). After PR n's groups are committed and checked, `/solo:pr-ready <base>` runs on it before PR n+1 starts, so review fixes land before the next branch forks. E10.
- Fold rides in the last PR: fold.sh already refuses earlier (E5), open-pr.sh only demands `Closes` when the archive is added (E6). Earlier PRs skip pr-ready section 4 and their body says "part n of m" plus `Refs`. `set-status.sh done` runs only on the last PR (E11). No script change.
- Ship loops execute + pr-ready once per PR. E12.
- This change: ~150 counted lines, one PR, no tags.

## Risks / Trade-offs
- Planner estimates can be wrong; open-pr.sh is the backstop, and an over-estimate costs only a smaller PR.
- `/solo:writer` could reword the `Oversize:` line; pr-ready text says that line passes unchanged.
- A PR under the limit, or with an `Oversize:` line, is not checked for being based on its base, so a rewritten parent PR stays invisible to the script there; the restack step in the skills covers it.

## Open Questions
None.
