---
name: pr-ready
description: Pre-PR gate — slop pass, reviewer pass, fix every finding, fold fixes into existing commits, fold the change's delta specs into openspec/specs/ and archive it, then open the PR (merged by rebase, never squash). Use whenever a branch is about to become a PR, or when a PR was opened without this pass. Does not plan or implement features.
argument-hint: [base branch, default main]
allowed-tools:
  - Bash(git status --short --branch)
---

# PR ready

Branch state at load:

!`git status --short --branch || true`

Base = `$ARGUMENTS` or `main`. A `fatal:` line above means the session is not in a work tree: move into the branch's worktree first. Must be on a non-`main` branch with commits ahead of base. Stacked PR n: after any rewrite of PR n-1's branch (review fixups, autosquash, force-push), rebase PR n onto it before this gate (`git rebase --onto <PR n-1's branch> <PR n-1's old tip>`); open-pr.sh refuses an over-limit PR that is not based on its base.

Before choosing a lane, strip `refs/remotes/origin/` or `origin/` from Base to get the bare `<base>` and run `git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>`. Git ranges below use the full name `refs/remotes/origin/<base>` as `<ref>`, because a tag wins over a short name. Scripts and skills take the bare `<base>`.

## 0. Small-fix lane
Take this lane when all of these hold: one commit ahead of base (`git rev-list --count <ref>..HEAD`), no `openspec/changes/<slug>/` on the branch, and `git diff --shortstat <ref>...HEAD` under about 30 changed lines. Then:
- Slop: read the diff yourself and fix what you find. Do not invoke `/solo:slop` or `/solo:review`, and do not dispatch a reviewer agent.
- Check: run only the tests that cover the changed files, plus lint. Do not run suites CI already runs (full e2e, pixel snapshots) unless CI is the thing being fixed.
- Fold: `git commit --amend --no-edit`. Skip section 4 and say "no change folder" in the PR body.
- Open and merge as in sections 5 and 6. CI is the gate: wait for its checks to pass before the merge.
Any condition fails → leave the lane and run sections 1 to 6.

## 1. Slop pass (own code only)
OpenCode only: before any edits, `git fetch origin <base>` if available (strip `origin/`), then `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> unknown`. After inline edits and before delegating, run `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> "$OPENCODE_SESSION_ID"`. No parent edits from dispatch through recording. For every child (even read-only or blocked), wait for completion, not the background tool's return, then run `${CLAUDE_SKILL_DIR}/../review/scripts/editors.sh record <base> <child-sessionID>`.

Invoke `/solo:slop` — scope = `git diff --name-only <ref>...HEAD`. Placeholder branches, bare `test.skip` and `.only` are blockers, not notes.

## 2. Review pass
Invoke `/solo:review <base>`. It reports `no review ran` → stop before the PR opens: show that line and ask the user with AskUserQuestion. `not independent` without `(approved)` → stop before folding or opening the PR and show why. Else fix all CRIT/WARN/CUT. No `ponytail:` marker survives: implement the upgrade or delete the marker because the ceiling does not apply. open-pr.sh refuses a branch that adds one after a comment token.

If slop, review or `/solo:comments` fixes change code covered by required target evidence, stop before folding or publishing. Commit fixes as fixups and rerun the affected checks as follows. Resume only with fresh evidence that they passed. For machine turns follow `${CLAUDE_SKILL_DIR}/../plan/references/handoff.md`.
- For an active `done` change, untick affected tasks, run `${CLAUDE_SKILL_DIR}/../plan/scripts/set-status.sh <slug> approved`, commit the changes and use the normal approved handoff before completion.
- For archived PR feedback, request a check-only return at the verified fixup tip instead of implementation: same commit, no archive edits, no `/solo:execute`.

## 3. Fold, don't stack — atomic, logically grouped
Section 2 reviews the full diff against the base, even after an earlier review. Never substitute a review of just the fixes.
No "cleanup"/"address review" commits. Amend the commit that introduced the code: `git commit --fixup <sha>` then `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash <ref>` (interactive editor is stubbed, so this squashes non-interactively). Then verify: `git log --oneline <ref>..HEAD` shows no `fixup!` lines; open-pr.sh refuses a `fixup!`, `squash!` or `amend!` commit.
Every commit must be one logical change (see `/solo:execute` step 10). A commit that bundles several slices (a whole multi-part feature, unrelated changes), or a history split by layer instead of by slice, is regrouped before the PR opens: `git reset --soft "$(git merge-base <ref> HEAD)"` (never `<ref>` itself: if the base moved on, that would revert it) and re-commit one feature slice per commit in dependency order, then check the final tree equals the old one (`git rev-parse HEAD^{tree}`). A branch whose single commit really is one logical change → `git commit --amend --no-edit` for fixes.

## 4. Fold the specs
Branch carries an `openspec/changes/<slug>/` → fold it here, inside the PR, so `openspec/specs/` and the code land together. One command, with a clean tree: `${CLAUDE_SKILL_DIR}/scripts/fold.sh <slug>`. Never run its steps by hand and never merge deltas by hand. It:
1. refuses while `tasks.md` has an unticked box or `Status:` is not `done`;
2. runs strict validation — a `MODIFIED … omits scenario(s)` error means main specs moved under you: copy the named scenarios into the delta, never drop them, then re-run;
3. runs `openspec archive` (`--skip-specs` when `.openspec.yaml` says `skip_specs: true`), which applies ADDED/MODIFIED/REMOVED/RENAMED to `openspec/specs/<capability>/spec.md` and moves the folder to `openspec/changes/archive/YYYY-MM-DD-<slug>/`;
4. strictly validates the living specs;
5. commits the result alone as `docs(spec): fold <slug>` with `Closes owner/repo#n` from the `Issue:` line. This is the one commit that is not a feature slice; nothing else goes in it.
Non-zero exit → fix what it names and re-run; do not work around it. Afterwards check its printed stat: only the capabilities the proposal listed changed under `openspec/specs/`.
No change folder on the branch (one-liner, hotfix) → skip this section and say so in the PR body.
Stacked plan (group headings tagged `(PR n, ~N lines)`): run the fold in the last PR only — the one whose groups finish `tasks.md` and whose `/solo:execute` ran `set-status.sh <slug> done`; fold.sh refuses earlier because later boxes are unticked. An earlier PR skips this section; its body says "part n of m" of the change and carries `Refs owner/repo#n`, never `Closes`.

## 5. Open
More than 800 changed lines ahead of `<base>` (not counting `openspec/`, lockfiles, `linguist-generated` and binary files) → open-pr.sh refuses. Split into stacked PRs (a branch per PR, each based on the previous one; pass the previous branch as `<base>`), or add an `Oversize: <reason>` line to the body when the size cannot be split. Under 500 lines is fine.

After all rewrites and any spec fold, fetch the base the PR merges into, because a local `<base>` can be stale: `git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>` (strip `origin/` from `<base>`). Note two full commit IDs: `<base-id>` = `git rev-parse refs/remotes/origin/<base>`, `<head-id>` = `git rev-parse HEAD`. Always use the full ref name for the base: a tag named `origin/<base>` wins over the short one. Verify lint + the check at every commit between them: `${CLAUDE_SKILL_DIR}/../plan/scripts/verify-commits.sh <base-id> -- bash -c '<install deps> && <check>'`. In the small-fix lane use only section 0's checks on the final commit. Keep all required target checks current.

The main session may run a long check in the background only if isolated and tracked by host completion notifications. On interruption, the host must cancel and settle the whole job, including child processes, before cleanup. Otherwise run it in the foreground. While waiting, only draft PR text in memory. Do not edit, mark work complete or publish. Pending, lost, cancelled, failed or stale result → stop until a current run succeeds.

Freshness check, in sections 5–6 before each question and again after the yes, before each write: fetch the base again and compare the live base (`refs/remotes/origin/<base>`) and head IDs and required commands with the successful run. The live head is the local tip of the pushed branch before a push and the PR's `headRefOid` before a merge. On drift, stop, discard prior approval, reverify the final range with new IDs, refresh the preview and ask again. Never swap in a new ID without a new run.

Write the body to a file outside the repo (the tree must stay clean). The body lists the requirements added, modified and removed per capability (or says there was no change folder). When the plan names an issue (`/solo:plan #n`, or the `Issue:` line of the archived `proposal.md`), the body also carries `Closes owner/repo#n` so merge closes it (in a stack, the last PR only); no issue, no `Closes`. Run the body prose through `/solo:writer` in embedded mode before writing the file; an `Oversize:` line passes through unchanged. Then run `${CLAUDE_SKILL_DIR}/scripts/open-pr.sh <base> --title "<type(scope): subject>" --body-file <file> --base-id <base-id> --head-id <head-id> --dry-run` and show the per-commit results and both IDs alongside its output: the pushes and `gh` writes it would make. Run the freshness check, then AskUserQuestion: push and open / stop. Continue only on yes: run the freshness check again, then the same command with the same IDs, without `--dry-run`. It fetches the base itself, refuses an ID that no longer matches before any write and pushes only `<head-id>`. It derives the `type:feat|bug|chore` label from the commit subjects, creates the label when the repo lacks it, pushes, opens the PR assigned to `@me`, or force-with-lease pushes and updates the branch's already-open PR, refuses a body missing the `Closes owner/repo#n` of an archived `proposal.md`, and refuses an oversized PR without an `Oversize:` line. Never run its steps by hand. Print the URL it returns.

## 6. Merge (when the user says merge)
Rebase-merge keeps the slices on the base branch. Never squash-merge: it flattens the atomic history into one commit.
A stack merges from PR 1 up: merge PR 1, merge-pr.sh retargets PR 2 onto the base branch, and so on. Never merge a later PR into its parent branch: `Closes` only fires on the default branch, and the fold must land there.
Before asking and again before merging, confirm the PR head and base match the verified `<head-id>` and `<base-id>` and all required checks, including required CI, passed for that revision. On a mismatch, missing evidence or an unsuccessful check, withhold the merge question and stop.
Run `${CLAUDE_SKILL_DIR}/scripts/merge-pr.sh <n> --base-id <base-id> --head-id <head-id> --dry-run` and show the check results and both IDs alongside its output, in order: squash merging switched off when the repo still offers it, the `--rebase` merge, every open PR stacked on the branch retargeted to its base, and the branch delete. Run the freshness check, then AskUserQuestion: merge / stop. Continue only on yes: run the freshness check again, then the same command with the same IDs, without `--dry-run`. It refuses a PR whose head or base no longer matches the IDs, a PR that is not open, a draft, a PR that conflicts, is blocked, is behind its base or whose merge state GitHub has not computed yet, and a repo without rebase merging, all before any write. The merge request itself requires `<head-id>`. It merges with `--repo`, so gh never touches local branches; children are retargeted only after the merge succeeded and before the branch is deleted. A failed branch delete or local fast-forward after the merge is only a warning. Never run its steps by hand.
For each retargeted child it prints the `git rebase --onto` and the lease push still to do, the push with a placeholder because the rebase makes new commits. Only when merge-pr.sh exited 0: run the rebase. Only then note the child's own `<child-base-id>` = `git rev-parse refs/remotes/origin/<base>` and `<child-head-id>` = `git rev-parse refs/heads/<child>`, verify the child's final range between them as in section 5 and show the results and both IDs with the pending lease push, its ID filled in: `git push --force-with-lease origin <child-head-id>:refs/heads/<child>`. Run the freshness check, then AskUserQuestion before each lease push. Continue only on yes: run the freshness check again, then push exactly that ID, never the branch name.
