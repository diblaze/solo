# Machine handoff

## Rules

- Whenever another machine must act, in either direction, give the user a self-contained, copy-paste-ready prompt in one fenced block addressed to the next session. Name the destination role, repository, task, checks, stop conditions and what to send back; for code work include the verified branch and full commit ID. Apply this to outbound work, returns and corrections. Expand the instructions below into plain text within that block, without nested fences or references to other templates.
- The user copies text between sessions. Work locally only: never connect to, probe, configure or install anything on the other machine. In every prompt, omit hostnames, addresses, home paths, account names and credentials. Fill every field, including the complete Return format in an Outbound or Correction prompt.
- Send committed work only. Verify origin has one fetch and one push URL for the same repository before pushing; the spellings may differ. If a push is needed, show the exact push and ask on the pushing machine. Without a yes, no push and no prompt. Never force-push. Get a fresh yes for each push and a separate yes for the merge through Solo's pr-ready gate.
- Locate `scripts/handoff-state.sh` inside Solo's plan skill. Run it by full path without arguments. On failure stop and report; otherwise use its branch and full commit ID. Once handed over, stop writing to that branch until the work returns or the user takes it back and voids the prompt. Remind the user of both options if asked to edit meanwhile.
- Copy its `lfs:` line into Outbound, including corrections. Both forms of the script refuse missing Git LFS tools or content when LFS is in use.
- After the first handoff, no machine may rewrite pushed commits until the final pr-ready gate. Leave `git commit --fixup <commit>` commits for that gate to fold.
- On return, match the change, original branch and sent ID to the outbound prompt. Follow Return below, including `scripts/handoff-state.sh <returned-commit> <sent-commit>`. For a refused return, use Return's LFS recovery or read-only reconciliation instructions, not a Correction. Inspect the added commits and check results before ticking any check-only tasks.
- Show the other machine's editing models and review result as reported; never record them as local evidence. Have Solo's review gate ask the user about unattributed edits before dispatch; reported evidence cannot establish an independent review.
- If a requirement changes, return to the planning gate and write no correction. For a failed check or finding that needs the other machine, send a Correction.

## Outbound

To the <destination role> session in `<repository>`: work on approved change `<change>`, branch `<branch>`, sent commit `<full commit ID>`. `lfs: <yes or no>`. Your task groups: `<task groups>`. Checks: `<checks>`. Stop conditions: `<additional stops>`.

Use your own native disk, worktree and dependency and build caches. If shared or mounted from another system, ask for a native worktree and do not build. For a missing tool, report it and install nothing. Work locally only. Pass text through the user; omit private machine, account and credential details.

1. Confirm this prompt is still valid. On any error, dirt or mismatch, stop and report; never reset, stash or force. Run `git fetch origin refs/heads/<branch>` and require `git rev-parse FETCH_HEAD` to equal the sent ID before creating or updating a worktree.
2. Before adding a native worktree, refuse an occupied path and never force. If there is no local branch `refs/heads/<branch>`, run `git worktree add -b <branch> "<native path>" <full commit ID>` without disturbing the current checkout and continue in it. For an existing branch, run `git worktree list --porcelain`. If it has no worktree, run `git worktree add "<native path>" <branch>` and continue in it. Otherwise use only its clean native worktree; stop if unavailable.
3. There, check `git branch --show-current` equals `<branch>` and `git status --porcelain --untracked-files=all --ignore-submodules=none` succeeds with empty output before and after updating. Run `git merge --ff-only <full commit ID>` and check `git rev-parse HEAD` equals `<full commit ID>`.
4. From the worktree root in Git Bash or another binary-safe shell, run `git ls-files -z --stage`. Skip symlinks (index mode `120000`) even when checked out as text. Pass only the paths after the first tab in each remaining NUL-delimited record to `git check-attr --cached -z --stdin filter`, preserving NUL separators. Check every stage succeeded. Read NUL-separated path, attribute and value triples. Exempt empty regular files, not missing files. Reject any regular file containing a complete LFS pointer even if its tracking rule was removed. For `lfs: yes` or any remaining path with `filter` set to `lfs`, run `git lfs ls-files` locally. Require a nonempty listing and `*` (full content) for every nonexempt LFS path. For `-` (pointer), missing files or entries, a missing tool or a failed check, stop and report the affected files or error; do not build or commit. Install nothing.
5. Use Solo's execute skill for only the named groups. Add commits only; use `git commit --fixup <commit>` for fixes to received work. For checks alone, run them without edits or ticks and return the sent ID. Leave completion, PR and merge to the sender.
6. Recheck the branch and clean tree. Verify origin has one fetch and one push URL for the same repository before pushing. Repeat the LFS check before any push or return using the current paths, not the sent `lfs:` flag. An empty listing is valid after removing the last asset. If commits were added, show `git push origin HEAD:refs/heads/<branch>` and ask for a fresh yes here before pushing; never force-push. Without approval stop and report, no handoff. Verify the exact `refs/heads/<branch>` line from `git ls-remote origin refs/heads/<branch>` matches `git rev-parse HEAD`. Stop writing when you return the work.

Return format: send back a self-contained, copy-paste-ready prompt in one fenced block addressed to the next session, the `<sender role>` session. Use the same format whenever another machine must act, in either direction. <Insert the Return text here with the sender as destination and its next steps filled in; leave the evidence fields for the receiver.>

## Return

To the <destination role> session in `<repository>`: verify the return for change `<change>`, branch `<branch>`, sent `<full commit ID>`, returned `<final pushed commit ID>`.
For each check: `<command and result from this turn, or not run with reason>`.
Editors: `<editing models>`. Review: `<review result>`. Remaining: `<unfinished work>`.
Use only observed results. Omit private details.

Check the change, branch and sent ID against the outbound prompt. Require the original branch checked out and clean at the sent ID. Fetch `refs/heads/<branch>` from origin, match `git rev-parse FETCH_HEAD` to the returned full ID and run `git merge --ff-only FETCH_HEAD`. In Solo's plan skill locate `scripts/handoff-state.sh` and run it by full path with `<returned-commit> <sent-commit>`. Inspect added commits and run `<checks on return>`. Stop and report any failure, mismatch or `<stop conditions>`. Treat models and review as reported only. Never rewrite pushed commits until the final pr-ready gate. On acceptance, `<next task>`.

If the LFS tool or files are missing locally, stop and report the error or files to the user here. Install nothing. After resolution rerun `scripts/handoff-state.sh <returned-commit> <sent-commit>` at the same verified HEAD, then resume the checks on return.
Only if origin lacks LFS content, give the user a fenced prompt to the returning session naming the affected files. Ask it to verify the objects at the returned commit, get a fresh yes before any upload and report the result or blocker only; no new Return.

If branch or commit verification fails, including a remote tip mismatch, stop: no unverified handoff. For reconciliation give the user a fenced prompt to the returning session naming the repository, change, branch, original sent ID and error. Require no edits or pushes. Ask it to check the clean branch and exact origin tip against its result and send a corrected Return with verified evidence, or report why it cannot.

If another machine must act in either direction, send back a self-contained, copy-paste-ready prompt in one fenced block addressed to the next session. Include its role, repository, verified branch and full commit ID, follow-up task, checks, stop conditions and what to send back. Otherwise report the result to the user.

## Correction

Use the same branch and a newly verified commit. Expand Outbound once with the correction groups, Return format, stop conditions and what to send back. Insert the correction below before the task, keeping the change, branch and commit but omitting the duplicate greeting. Give the user one self-contained, copy-paste-ready prompt in a fenced block addressed to the next session, in either direction.

To the <destination role> session in `<repository>`: correct `<observed>`. Expected: `<expected>`. Repeat: `<checks to repeat>`.
