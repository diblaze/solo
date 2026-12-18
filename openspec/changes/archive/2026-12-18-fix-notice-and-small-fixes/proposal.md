# Proposal

Status: done
Issue: diblaze/solo#42

## Why
`NOTICE` credits only humanizer, though three skills paraphrase Han and oh-my-claudecode. The plan gate prints its summary into chat right before a question dialog that hides it, and always pays for a fresh planner context. Several guards are prose only or brittle: the placeholder scan reads whole files, `review-md.sh`, the change scripts and the commit guard fail obscurely on an old Bash, `check-map.sh` misses `~~~` and longer fences, and `open-pr.sh` lets leftover `fixup!` commits and `ponytail:` markers through.

## What Changes
- `NOTICE` credits Han and oh-my-claudecode, and the derived skills carry an attribution header.
- The plan and ship approval question carries the plan summary in the approve option's preview, plus the Windows path under WSL.
- The plan is written inline when the session runs on Opus or the change is small; the planner agent is dispatched for Fable and for surfaces that need an explorer.
- The placeholder scan in execute reads only the lines the branch adds, through a read-only script.
- `review-md.sh`, every change script and the commit guard refuse, naming the Bash version they need, when the shell lacks the array features they use.
- `check-map.sh` skips links in tilde fences and in fences longer than three characters, and checks links after a fence closes.
- `open-pr.sh` refuses a branch with an unsquashed `fixup!`, `squash!` or `amend!` commit, or an added `ponytail:` marker.
- Review fixes: the placeholder scan stops with exit 2 when a git call fails, skips the secret files, keeps renames, merged hunks and quoted paths right; the marker check masks code spans and Markdown headings and catches a marker right after code; `check-map.sh` drops fences before it reads the root Map and Parent comments; the commit guard reads quotes, heredocs, command substitutions and subshell directories; plan and ship define revise, and ship asks no second approval; CI checks pull requests on every base branch; README names `jq`.

## Capabilities
### New Capabilities
- `plan-gate`: how the plan approval question carries the summary, what revise does, and when the plan is written inline or by the planner agent
- `placeholder-scan`: which lines the pre-review placeholder scan reads, what blocks and which skips pass
### Modified Capabilities
- `skill-loading`: the placeholder scan joins the read-only calls that run without a prompt
- `review-rules`: adds a requirement that a too-old shell is refused by name
- `change-scripts`: adds a requirement that a too-old shell is refused by name
- `workflow-guards`: adds a requirement that the commit guard names a too-old shell, and makes the guard read shell quoting and heredocs
- `directory-map`: adds a requirement on which fenced examples the link check skips
- `pr-open`: adds requirements refusing unsquashed fixup commits and ceiling markers

## Impact
`NOTICE`; headers of `skills/brainstorm/SKILL.md`, `skills/investigate/SKILL.md`, `skills/slop/SKILL.md`; `skills/plan/SKILL.md` steps 3 to 5; `skills/ship/SKILL.md` steps 2 and 3; new `skills/execute/scripts/placeholders.sh` and `placeholders.test.sh`, `skills/execute/SKILL.md` step 8 and `allowed-tools`; `skills/review/scripts/review-md.sh` and its test; `skills/plan/scripts/common.sh` and `scripts.test.sh`; `skills/execute/scripts/commit-guard.sh` and its test; `skills/map/scripts/check-map.sh` and its test; `skills/pr-ready/scripts/open-pr.sh` and its test; `tests/guards.test.sh`; test lists in `AGENTS.md`, `README.md`, `lefthook.yml`, `.github/workflows/ci.yml`; `README.md` script rows and Install prerequisites; `skills/pr-ready/scripts/AGENTS.md`; `.github/workflows/ci.yml` triggers. No dependency or config key. Estimate about 350 changed lines, one PR.
