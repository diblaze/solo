<!-- Parent: ../../AGENTS.md -->
# skills/pr-ready/scripts/

## Purpose
The scripts `/solo:pr-ready` runs to finish a branch: fold the change's delta specs into `openspec/specs/` and archive it, push and open or update the labelled PR, then merge it by rebase.

## Key files
| File | Purpose |
| --- | --- |
| fold.sh | Archives the change and commits `docs(spec): fold <slug>`; refuses unticked tasks, a Status other than done, tracked changes, or untracked files under `openspec/` (other untracked files are ignored) |
| open-pr.sh | Pushes only the approved `--head-id` and opens the PR labelled by commit type and assigned to `@me`. `--draft` creates a draft or refuses before any write unless the branch has at most one open PR and that one has `isDraft: true`. `--draft --autopilot <run>` writes only what the run's single-use grant holds. Refuses a fetched base or `HEAD` that is not the approved full ID, a detached `HEAD` and tracked changes, ignores untracked files, refuses more than 800 changed lines without an `Oversize: <reason>` body line (an over-limit branch not based on its base is told to rebase), an unsquashed `fixup!`, `squash!` or `amend!` commit, and an added `ponytail:` marker after a comment token outside inline code spans and Markdown heading hashes; `--dry-run` prints the writes |
| merge-pr.sh | Rebase-merges a PR with branch delete, refusing a PR from another repository and a head or live base that is not the approved full ID: squash off first, stacked children retargeted, local base fast-forwarded; `--dry-run` prints the writes |
| open-pr.test.sh | Offline test of `open-pr.sh` and `merge-pr.sh` with a local bare origin and a stub `gh` |

## For AI agents
- Test: `bash skills/pr-ready/scripts/open-pr.test.sh` (covers `open-pr.sh` and `merge-pr.sh`; `fold.sh` is covered by `skills/plan/scripts/scripts.test.sh`).
- All three scripts source `skills/plan/scripts/common.sh` (`skills/pr-ready/scripts/fold.sh:8`, `skills/pr-ready/scripts/open-pr.sh:50`, `skills/pr-ready/scripts/merge-pr.sh:27`).
- `open-pr.sh` refuses a body missing the archived proposal's `Closes owner/repo#n` (`skills/pr-ready/scripts/open-pr.sh:114`).
- `open-pr.sh` refuses more than 800 changed lines ahead of base unless the body has an `Oversize: <reason>` line; `openspec/`, lockfiles, `linguist-generated` paths and binary files do not count; paths are read unquoted (`-z`), a rename counts under its new path, and `linguist-generated` comes from the committed `.gitattributes` of the approved head (`check-attr --source`), never an untracked one (`skills/pr-ready/scripts/open-pr.sh:117-137`).
- Over the limit and not based on `origin/<base>` (a rewritten parent PR in a stack) → it refuses with "rebase onto it first" instead of the size; a branch merely behind its base still opens (`skills/pr-ready/scripts/open-pr.sh:135`).
- After the ID comparison `open-pr.sh` reads history, content and attributes only from the two captured IDs, never `HEAD` or `origin/<base>`, which can move meanwhile (`git --attr-source`, git 2.41+; `skills/pr-ready/scripts/open-pr.sh:60`). `gh pr create` gets `--head`, so gh pushes nothing itself.
- `open-pr.sh` compares origin's push URL with the repository `gh` opens the PR in. The same repository, under any URL form, keeps a bare `--head <branch>`. A user's fork of it gets `--head <owner>:<branch>`. Either way the base must have the approved ID in the PR's repository too, because origin can fetch from another one. An organization's fork, any other repository, another host, an unreadable URL or a second push URL is refused before the first write. The URL can hold a password, so only host, owner and name reach `gh` or a message, and what git prints on a failed fetch or push is redacted. An open PR is updated only when its head repository is origin's.
- `--autopilot` is the only path that calls `skills/autopilot/scripts/run.sh`: `use <run> publish` gets the recomputed writes on stdin before the push (`skills/pr-ready/scripts/open-pr.sh:206`) and the draft's write again right before it (`skills/pr-ready/scripts/open-pr.sh:217`), because the run, its grant or the draft can change during the push. A refusal pauses the run. Work out every write before the first call and discover none after it. The body is checked on a private copy, and `gh` gets the text `use` prints on stdin (`--body-file -`), never the file. The push pins the commit seen on origin, without tags or submodules; a fork is refused and a missing label is never created.
- `merge-pr.sh` finds the head branch by name (children, delete), so it goes on only when `gh` says `isCrossRepository` is `false`. `gh repo` ignores `GH_REPO`, so both scripts pass it by name.
- `merge-pr.sh` prints a child's lease push with `<child-head-id>`: the rebase makes new commits, so the ID to verify, approve and push exists only after it.
- Writes need `--base-id` and `--head-id`, the full IDs that were verified and approved; `--dry-run` may leave them out. Both scripts compare them before the first write. `open-pr.sh` fetches the base itself and pushes the ID, not `HEAD`; `merge-pr.sh` reads the base branch last and passes `--match-head-commit`.
- Every remote write goes through `write()` so `--dry-run` stays honest (`skills/plan/scripts/common.sh:20`).

## Dependencies
- Internal: `skills/plan/scripts/` (`common.sh`, `openspec.sh`); `skills/autopilot/scripts/run.sh` for `open-pr.sh --autopilot` only.
- External: `git`, `gh`, `rg`, `openspec` or `npx`.
