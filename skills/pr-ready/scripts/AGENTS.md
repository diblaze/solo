<!-- Parent: ../../AGENTS.md -->
# skills/pr-ready/scripts/

## Purpose
The scripts `/solo:pr-ready` runs to finish a branch: fold the change's delta specs into `openspec/specs/` and archive it, push and open or update the labelled PR, then merge it by rebase.

## Key files
| File | Purpose |
| --- | --- |
| fold.sh | Archives the change and commits `docs(spec): fold <slug>`; refuses unticked tasks, a Status other than done, tracked changes, or untracked files under `openspec/` (other untracked files are ignored) |
| open-pr.sh | Pushes and opens the PR labelled by commit type and assigned to `@me`; refuses tracked changes, ignores untracked files, refuses more than 800 changed lines without an `Oversize: <reason>` body line (an over-limit branch not based on its base is told to rebase), an unsquashed `fixup!`, `squash!` or `amend!` commit, and an added `ponytail:` marker after a comment token outside inline code spans and Markdown heading hashes; `--dry-run` prints the writes |
| merge-pr.sh | Rebase-merges a PR with branch delete: squash off first, stacked children retargeted, local base fast-forwarded; `--dry-run` prints the writes |
| open-pr.test.sh | Offline test of `open-pr.sh` and `merge-pr.sh` with a local bare origin and a stub `gh` |

## For AI agents
- Test: `bash skills/pr-ready/scripts/open-pr.test.sh` (covers `open-pr.sh` and `merge-pr.sh`; `fold.sh` is covered by `skills/plan/scripts/scripts.test.sh`).
- All three scripts source `skills/plan/scripts/common.sh` (`skills/pr-ready/scripts/fold.sh:8`, `skills/pr-ready/scripts/open-pr.sh:26`, `skills/pr-ready/scripts/merge-pr.sh:14`).
- `open-pr.sh` refuses a body missing the archived proposal's `Closes owner/repo#n` (`skills/pr-ready/scripts/open-pr.sh:44`).
- `open-pr.sh` refuses more than 800 changed lines ahead of base unless the body has an `Oversize: <reason>` line; `openspec/`, lockfiles, `linguist-generated` paths and binary files do not count; paths are read unquoted (`-z`), a rename counts under its new path, and `linguist-generated` comes from the committed `.gitattributes` (`check-attr --source HEAD`, git 2.40+), never an untracked one (`skills/pr-ready/scripts/open-pr.sh:47-67`).
- Over the limit and not based on `origin/<base>` (a rewritten parent PR in a stack) → it refuses with "rebase onto it first" instead of the size; a branch merely behind its base still opens (`skills/pr-ready/scripts/open-pr.sh:66`).
- Every write goes through `write()` so `--dry-run` stays honest (`skills/plan/scripts/common.sh:19`).

## Dependencies
- Internal: `skills/plan/scripts/` (`common.sh`, `openspec.sh`).
- External: `git`, `gh`, `rg`, `openspec` or `npx`.
