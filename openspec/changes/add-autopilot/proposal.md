# Proposal

Status: approved
Issue: diblaze/solo#67

## Why
Every Solo workflow stops for a person at plan approval and again before the push, so a request cannot run from start to a testable result while the user is away. `/solo:ship` keeps those pauses on purpose; an unattended run needs its own opt-in mode with its own limits.

## What Changes
- Add `/solo:autopilot` (`@solo-autopilot` in OpenCode): one request runs through plan, tracking issue, implementation, checks, independent review and per-commit verification to a draft pull request, with no question on the way
- The run is allowed only by a policy file the user writes outside every repository; Solo never creates or edits it, and refuses an unsafe, unknown or changed policy
- The policy never overrides a standing rule: where an instruction in force asks for a person, the run starts only when the user wrote an exception for autopilot into that instruction themselves; Solo edits no instruction file and no host permission
- A run starts only in a clean work tree on its own fresh branch and is bound to both; it records the outputs the request asks for, and reports success only when each one holds at the published revision
- Each decision a person would make is taken from a run-scoped grant and only for the steps the policy names; anything else pauses the run with a recorded reason
- Limits on minutes, attempts per step, agent dispatches and builds; run state is kept privately so a new session continues or the user resumes
- Open a pull request as a draft on request, and refuse to update it unattended once a person marked it ready
- Publication writes only the run's own branch and its own draft; the draft says no person reviewed it and lists what is pending; the run never merges, marks ready, completes or folds the change, and never approves appearance
- A requested playable build counts only with the policy's runner for that platform, a passed launch check on the packaged build, a package fetched back from its private location whose bytes match its digest, and the requested captures; the final report gives the private location, digest, how to launch and the pull request URL
- A requested remote check runs as the policy's named check on the published revision
- Every other workflow keeps its approval points

## Capabilities
### New Capabilities
- `autopilot`: explicit start, user-owned policy, standing rules, bound work tree, scoped grant, limits, pauses, resumable state, requested outputs, verified draft publication, human acceptance, playable build, private package, remote check
### Modified Capabilities
- `pr-open`: adds "Draft pull request on request"
- `workflow-guards`: "Remote writes need the user's yes" gains the run grant as the yes for the run's own push and draft pull request, nothing else
- `machine-handoff`: "Machines stay under the user's control" lets an autopilot run start only the policy's build runner and named remote check, and sends no implementation work

## Impact
- New: `skills/autopilot/SKILL.md`, `skills/autopilot/scripts/policy.sh`, `run.sh` and their two test suites, `evals/autopilot/`, `not-autopilot.md` graders in `evals/plan`, `evals/execute`, `evals/pr-ready`, `evals/gamedev` and `evals/ship`.
- Edited: `skills/pr-ready/scripts/open-pr.sh` (`--draft`) and its test, `tests/guards.test.sh`, `scripts/test-suites.sh`, `tests/suites.test.sh`, `README.md`, `AGENTS.md`, `skills/AGENTS.md`, `skills/pr-ready/scripts/AGENTS.md`, `evals/run.sh` (count comment), the skill lists in `.claude-plugin/plugin.json` and `marketplace.json` (not `version`).
- CI installs FFmpeg to decode capture fixtures in the offline suite.
- Unchanged: the text of plan, execute, review, pr-ready, ship and gamedev, `merge-pr.sh`, `opencode/install.sh`, hooks. No change to Helmshift or to any game repository.
- Setup the user does by hand before first use, none of it by Solo: the policy file, the autopilot exceptions in their own standing instructions, the host's permission rules, the trusted runner. `jq` is required.
- New private files on the user's machine: the policy under the user's config directory and run state under the user's state directory.
- No migration. Nothing changes for a user without a policy file.
- Estimate: about 1540 changed lines, three stacked PRs (about 745, 655 and 140).
