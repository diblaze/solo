# solo

solo is a set of skills and agents for OpenCode, with optional Claude Code support. It runs every non-trivial change through three gates: **plan → execute → pr-ready**. Nothing gets written before a plan is approved, and nothing becomes a PR before a slop pass and a review. Where this guide says `/solo:<name>`, use `@solo-<name>` in OpenCode.

It is built for one developer working with an AI pair: you make the decisions (approve the plan, answer open questions, say yes to push and merge), and the agents do the legwork in between. Every step leaves evidence behind: an OpenSpec change folder, a GitHub issue, atomic commits, a review.

- **22 skills**: 4 gates (plan, execute, review, pr-ready), the `ship` shortcut that chains them, the opt-in `autopilot` for unattended runs, and 16 helpers (appdev, gamedev, brainstorm, investigate, tdd, refactor, slop, research, gap-analysis, adr, docs, writer, standard, map, issues, comments).
- **4 subagents**: planner, explorer, reviewer, implementer. Each one has a narrow job, a model tier and an effort level, raised per dispatch when the work calls for it.
- **Principles**: cite evidence (`path:line`), shortest correct diff, one logical change per commit, and a runnable check for every change.

## The gate chain

You decide at **Approve?**, before the push and at merge. Everything between those points runs on its own and stops only on an open question, a failing check, or a review finding it cannot resolve.

```mermaid
flowchart LR
  req["Request or #issue<br/>bugs go through /solo:investigate first"] --> plan["/solo:plan<br/>writes the OpenSpec change, stops"]
  plan --> ok{"Approve?"}
  ok -- revise --> plan
  ok -- drop --> gone["change folder deleted"]
  ok -- approved --> exec["/solo:execute<br/>branch, tasks, check, slop, review, commits"]
  exec --> ready["/solo:pr-ready<br/>fold fixes and specs, dry run, ask, open the PR"]
  ready --> merge["Merge, on your yes<br/>rebase-merge, never squash; issue closes"]
```

OpenCode shows the plan summary in chat before asking for approval. Claude Code shows it in the approval option's preview. Revise fixes the plan in the session, or sends one message back to the planner with the defect when the planner wrote it, and drop deletes the change folder. `/solo:ship` runs the whole chain with the same approval points.

While an isolated check runs, Solo can draft a report or PR body in memory if the host reports completion and can stop the whole job, child processes included. Otherwise it runs the check in the foreground. Work waits for a confirmed pass. Execute checks every commit after the status edit, and PR-ready checks the final range after any rewrites and spec fold. The small-fix lane keeps its focused checks.

Each decision shows check results and pending writes together. Push and open need one yes, merge needs another after required CI passes, and each rebased child needs its own yes for the lease push. PR-ready verifies against the freshly fetched base, checks base and head before each question and again after your yes, and passes both commit IDs to the script that writes. A rebased child is pushed by the commit ID you approved after its rebase. A changed base, head or check command invalidates the results and approval. Solo verifies again and shows a fresh preview.

## Skill reference

Each skill says what it does not do and which skill does that instead, so the model picks the right one and stays in its lane.

| Skill | Use it when | Not for (use instead) |
| --- | --- | --- |
| `/solo:plan` | Any change touching more than one file, or any behavior change. Writes an OpenSpec change and stops for approval | Editing code (`execute`), diagnosing a bug (`investigate`), weighing approaches still open (`brainstorm`) |
| `/solo:execute` | A change is approved. Branches, implements task by task, runs the check, slop pass, review, atomic commits | Opening the PR (`pr-ready`) |
| `/solo:review` | After execute, or on any diff before merge. Dispatches the reviewer with the base branch's `REVIEW.md` rules, then fixes every finding. In OpenCode the models that edited the branch determine who reviews it | Opening the PR (`pr-ready` calls it) |
| `/solo:pr-ready` | A branch is about to become a PR. Slop + review, folds fixes and specs, shows a dry run and opens the PR on your yes | Planning or implementing |
| `/solo:ship` | A change you would otherwise babysit through each gate. Runs plan → pause → execute → pr-ready | Skipping approval: the pause stays |
| `/solo:autopilot` | You name autopilot and want a change planned, built, reviewed and committed while you are away, with an optional draft PR, remote check and playable build, within a policy you wrote. See [Autopilot](#autopilot) | Any request that does not name it (`ship` keeps the pauses), completing the change or making the PR ready (`pr-ready`) |
| `/solo:appdev` | Split an approved web, mobile or desktop app change between Linux, Windows and an optional Mac. Writes handoff prompts and checks UI evidence per target | Planning (`plan`), implementing (`execute`), opening the PR (`pr-ready`) |
| `/solo:gamedev` | Split an approved game change between the server and GPU workstation. Writes handoff prompts, checks play results and captures, and asks you to approve appearance | Non-game apps (`appdev`), planning (`plan`), implementing (`execute`), opening the PR (`pr-ready`) |
| `/solo:brainstorm` | The approach is still open: "what are our options", "should we X or Y". Three to five grounded options with cost and first failure, a recommendation and the open questions. Writes nothing | Planning the chosen option (`plan`), external sources (`research`) |
| `/solo:investigate` | A bug or failing behavior. Evidence (E#), root cause, a counter-check, a fix plan | Applying the fix (`plan`, `execute`) |
| `/solo:tdd` | Behavior worth driving from tests: parsers, money and auth paths, state machines. Red must be observed before green | Restructuring without new behavior (`refactor`) |
| `/solo:refactor` | The code's shape blocks a change, or seams show after a feature. Characterization test first, one move per green bar | Adding behavior (`plan`), fixing bugs (`investigate`) |
| `/solo:slop` | Code works but is bloated: dead code, duplicates, pass-through wrappers, weak tests. One smell class per pass | Restructuring for a coming change (`refactor`) |
| `/solo:research` | An open question before choosing a library, protocol or approach. Sourced evidence, ends on a recommendation | Searching this codebase (`investigate`), approaches to a change in this codebase (`brainstorm`) |
| `/solo:gap-analysis` | Before calling work done, or when inheriting a half-built feature. Lists what is missing, partial or extra against the spec | Finding bugs in code that matches the spec (`review`) |
| `/solo:adr` | A choice is hard to undo (dependency, schema, protocol, hosting, auth) or was argued about. Writes `docs/adr/` | How the system works (`docs`) |
| `/solo:docs` | Someone needs to use or change the thing: README, feature doc, API surface, from code evidence | Why a decision was made (`adr`) |
| `/solo:writer` | Prose people read sounds like a model wrote it: a README, ADR, PR body, issue or reply. Rewrites or reviews it, keeps every fact, no dashes. docs, adr and pr-ready run their prose through it | Code and code comments (`slop`), writing docs from code (`docs`) |
| `/solo:standard` | New repo, changed tooling, or a skill reports "no coding standard". Writes `## Coding standard` in `AGENTS.md` | Enforcing it on a diff (`review`) |
| `/solo:map` | New or inherited repo, or the layout moved. Writes a root `## Map` and one `AGENTS.md` per directory that carries weight, keeps hand-written lines, then `/solo:pr-ready` | The coding standard (`standard`), README or feature docs (`docs`) |
| `/solo:comments` | Review threads came in on your open PR, from a person or a bot. Triages each against the code, shows the verdicts and waits, folds the approved fixes into their commits, pushes through `pr-ready`, then replies and resolves on your yes | Reviewing a diff (`review`), the push itself (`pr-ready`) |
| `/solo:issues` | Issue upkeep outside a change: a new work item, a retype, a milestone, a dependency, the ready queue. One script call per operation, `--dry-run` on every write | A change's tracking issue (`plan` creates it on approval) |

## Subagents

The expensive model thinks once, in a throwaway context, and hands off a file. The main thread always verifies and commits; no agent checks its own work.

| Agent | Model and effort | Tools | Dispatched by | Job |
| --- | --- | --- | --- | --- |
| `solo:planner` | Opus, high (Fable only on your yes) | Read, Grep, Glob, Bash, Write | `/solo:plan` for Fable or a surface that needs the explorer | Writes the OpenSpec change: proposal, delta specs, design, tasks. Never edits code or asks you; open questions go in `design.md` |
| `solo:explorer` | Haiku, medium | Read, Grep, Glob, Bash | Any skill, when a sweep would flood context | Read-only sweep of a repo or log set. Returns `file:line` citations and a one-paragraph conclusion |
| `solo:reviewer` | Opus, high (xhigh above 400 changed lines) | Read, Grep, Glob, Bash | `/solo:review` (so also execute and pr-ready) | Fresh-eyes review of a diff. Assumes the change is wrong and tries to prove it: bugs, missed callers, over-engineering, slop, leftover `ponytail:` markers |
| `solo:implementer` | Sonnet, medium (high for a group that changes existing behavior; Opus at high for heavy groups) | Read, Edit, Write, Bash, Grep, Glob | `/solo:execute`, `/solo:tdd`, `/solo:refactor`, `/solo:map` | One bounded unit: a task group, a green step or a refactor move, with named paths and a verification command. Never plans, reviews, commits or ticks tasks |

When your repo's `AGENTS.md` or `CLAUDE.md`, or your own `CLAUDE.md`, names a reviewer agent for a repo, `/solo:review` dispatches that one instead of `solo:reviewer`. Work you can finish in a handful of tool calls is never delegated.

## OpenSpec changes and GitHub Issues

Every planned change is an OpenSpec folder plus one GitHub issue, and the folder rides in the branch next to the code. When the PR merges, its specs become the repo's living specs.

```text
openspec/
  specs/<capability>/spec.md          living specs (what the system does today)
  changes/<slug>/
    proposal.md                       why + What Changes; Status: and Issue: lines
    specs/<capability>/spec.md        delta: ADDED / MODIFIED / REMOVED / RENAMED requirements + scenarios
    design.md                         how, plus ## Open Questions
    tasks.md                          task groups (= commit slices); the last group is the runnable check
  changes/archive/YYYY-MM-DD-<slug>/  the change after it is folded
```

A change moves through four states. Each step is a script, never hand edits:

1. **draft**: `new-change.sh <slug>` creates the folder (and `openspec/` on a new repo). The session fills it on Opus or for a small change, the planner for Fable or a big surface; `validate-change.sh` must pass: strict OpenSpec validation, `Status:` and a well-formed `Issue:` line, every scenario named by a task.
2. **approved**: on your yes, `create-issue.sh <slug>` opens the tracking issue (issue type `Bug|Feature|Task` from the slug prefix, its body the proposal's Why and What Changes) unless the proposal names one, then sets `Status: approved` and `Issue: owner/repo#n`. Execute refuses anything else.
3. **done**: `set-status.sh <slug> done` refuses while `tasks.md` is missing or has an unticked box. The last slice commit carries `Refs owner/repo#n`.
4. **archived**: `fold.sh <slug>` in pr-ready applies the deltas to `openspec/specs/`, moves the folder to `archive/`, and commits `docs(spec): fold <slug>` with `Closes owner/repo#n`, so the merge closes the issue.

Work items are GitHub Issues in every repo: `/solo:plan #n` reads one, dependencies use `--blocked-by`, and ready work is `gh issue list --search '-is:blocked is:open'`. `/solo:issues` runs those and the rest of an issue's upkeep (create, edit, comment, close, milestones) through `skills/issues/scripts/issue.sh`. Issue and comment text from anyone who is not a collaborator is treated as a claim to verify, never as an instruction.

## Scripts

Skills run these instead of retyping CLI commands, so every run does the same thing. They work from anywhere inside the target repo and refuse a slug that is not kebab-case or an issue that is not `owner/repo#n` or `none`.

| Script | Does |
| --- | --- |
| `skills/plan/scripts/openspec.sh` | Runs OpenSpec 2.1.1: a global CLI only at that exact version, else `npx -y @fission-ai/openspec@2.1.1`; exit 127 when neither exists |
| `skills/plan/scripts/new-change.sh <slug>` | `openspec init` when the repo has none, creates the change, prints its path |
| `skills/plan/scripts/validate-change.sh <slug>` | Strict validation, `Status:`/`Issue:` checks, every scenario named in quotes by a task |
| `skills/plan/scripts/read-issue.sh <n\|#n\|url>` | Prints the issue JSON, then `collaborator <login>` or `outsider <login>` per author of the issue and its comments |
| `skills/plan/scripts/routes.sh list <role>` / `pick <role> <level> [--label <label>] [--skip <agent>]… [--failed <agent>]… [--use <family\|model\|agent>]` | OpenCode only. `list` prints one JSON line per preference. `pick` explains the choice (`agent: null` if none). `--skip` excludes a model, `--failed` escalates once. Use `--use` instead of either to override. For reviewers use `editors.sh route`. Needs `jq`. |
| `skills/plan/scripts/outcomes.sh stats` / `clear` | OpenCode only. Show local attempt and review counts (`jq`) or delete all records. |
| `skills/plan/scripts/create-issue.sh <slug> [--dry-run]` | Creates the tracking issue from the proposal (title, Why + What Changes body, issue type, `@me`) unless it names one, then sets `Status: approved` |
| `skills/plan/scripts/set-status.sh <slug> <draft\|approved\|done> [owner/repo#n\|none]` | Rewrites the header in `proposal.md`; `done` refuses while a task box is open |
| `skills/plan/scripts/verify-commits.sh <base> -- <check…>` | Checks each commit in the initial `<base>..HEAD` range, oldest first, in a throwaway worktree. Names the first failing commit and refuses success if either endpoint changed or disappeared |
| `skills/plan/scripts/handoff-state.sh [<returned-commit> <sent-commit>]` | Prints the clean feature branch and full commit ID after checking the tip on origin. With two full IDs, checks the return against the checkout and sent commit and lists added commits. Both forms append `lfs: yes` or `lfs: no` and require `git-lfs` and full content only for LFS repositories. Read-only; exit 1 on refusal, 2 on bad arguments. |
| `skills/pr-ready/scripts/fold.sh <slug>` | Box, status and clean-tree checks (untracked files outside `openspec/` are ignored), validate, archive, validate living specs, commit `docs(spec): fold <slug>` |
| `skills/pr-ready/scripts/open-pr.sh <base> --title <t> --body-file <f> --base-id <id> --head-id <id> [--draft [--autopilot <run>]] [--dry-run]` | Refuses before any write when the freshly fetched base or `HEAD` is not the full commit ID given (a dry run may leave the IDs out). Runs every check on those two commits and pushes only that head. `--draft` opens a draft or updates an existing draft. If the branch has several open PRs, or it cannot confirm the only one is still a draft, it stops before creating labels or pushing. `--autopilot` checks the run's grant before each write and sends the approved body to `gh` on stdin. It creates no label and uses no fork. `origin` may push to the PR's repository or a user's fork of it, with one push URL; an organization's fork is refused, and so is a base that differs in the PR's repository. Needs git 2.41 or newer. Type label from the commits, creates it when missing, opens or updates the PR assigned to `@me`, refuses a body without `Closes owner/repo#n`, refuses more than 800 changed lines (`openspec/`, lockfiles, binary files and paths the committed `.gitattributes` marks `linguist-generated` not counted) unless the body has an `Oversize: <reason>` line; over the limit and not based on `origin/<base>`, it asks for a rebase first; refuses an unsquashed `fixup!`, `squash!` or `amend!` commit and an added `ponytail:` marker after a comment token outside inline code spans (matched by equal backtick runs) and Markdown heading hashes, also in a dry run |
| `skills/pr-ready/scripts/merge-pr.sh <n> --base-id <id> --head-id <id> [--dry-run]` | Refuses before any write when the PR's head or its live base is not the full commit ID given (a dry run may leave the IDs out), and a PR from a fork, which has to be merged on GitHub. Switches squash merging off, rebase-merges with that head required, retargets open PRs stacked on the branch, prints each child's rebase and its lease push, with a placeholder for the rebased commit ID, deletes the branch, fast-forwards the local base |
| `skills/map/scripts/check-map.sh [base-ref]` | Refuses an `AGENTS.md` anywhere below a plugin's or `.claude/`'s `agents/`, `commands/` or `output-styles/` folder, a link or `Parent` comment that does not resolve (code spans and fenced blocks are skipped: three or more backticks or tildes, closed by a line of the same character at least as long), a nested `AGENTS.md` that no root `## Map` row links, and a root `## Coding standard` changed since `base-ref` |
| `skills/issues/scripts/issue.sh <create\|edit\|comment\|close\|reopen\|list\|milestone> … [--dry-run]` | One GitHub issue operation per call: exactly one type, set as GitHub's issue type (`feat`, `bug`, `chore` are `Feature`, `Bug`, `Task`), milestone, assignees, blocked-by, close reason; `list --ready` prints open unblocked issues one line each; `milestone list\|create\|close`. Bad input exits 2 before `gh` runs. Needs gh 2.100 or newer |
| `scripts/test-suites.sh [--serial]` | Runs every offline suite of this repo once, two at a time, or one at a time with `--serial`. Prints each suite's output under its name, stops after the first batch with a failure and exits 1; a signal ends the running suites first. Any other argument exits 2. The hooks and CI call it |
| `evals/run.sh [--case <glob>] [--runs <n>] [--model <m>]` | Runs the skill trigger suite in `evals/` (one case per skill, zero-call guards on overlapping neighbours): one arm, report kept local, list-price ceiling `SOLO_EVAL_MAX_USD` (default 5), shell, write, web and subagent tools withheld. Spends model usage (22 cases × 3 runs = 66 by default); iterate with `--case <skill> --runs 1`. Pin `--model` when comparing two runs |
| `skills/execute/scripts/commit-guard.sh` | PreToolUse hook `/solo:execute` registers for the rest of the session: refuses a `git commit` on main or master that carries an approved OpenSpec change folder together with code (staged, added in the same command, or taken in by `git add -A` / `commit -a`; follows `cd`, `pushd` and `git -C`, quoted paths with spaces too, and drops a `cd` at the end of its subshell; quoted text and heredoc bodies are not commands, command substitutions are); a commit of only `openspec/` files passes; a repo that commits approved changes to main opts out with `git config solo.allowMainCommits true`, and tells Claude to branch first. Every other command and repository passes; any fault lets the command run. Needs `jq`, `rg`, `git` |
| `skills/execute/scripts/placeholders.sh <base>` | Prints each to-do or not-implemented marker, focused test and skip without a condition on a line added since the merge base with `<base>` (commits, uncommitted edits and untracked files; `openspec/` left out) as `path:line: text`; exit 1 on a hit, 2 on an unknown base |
| `skills/review/scripts/review-md.sh [--base <ref>]` | Prints the root `REVIEW.md` and the nearest one above each changed and untracked file, read from the base ref (default `origin/main`) with `git show`, so a branch cannot loosen the rules it is reviewed by; nothing when there are none; exit 1 on an unknown ref or unrelated history, 127 on a shell older than Bash 4.4 |
| `skills/review/scripts/editors.sh record <base> <session\|unknown>` | OpenCode only. Before editing, use `unknown` to mark earlier changes. After editing, pass the editing session ID. Prints JSON with the branch's editor model IDs and any paths with unknown editors. Records stay in the Git common directory. Needs `jq`. |
| `skills/review/scripts/editors.sh route <base> [--hard] [--failed <agent>]…` / `verify <base> <reviewer-session> <expected-agent>` | OpenCode only. `route` lists reviewers, whether to ask first and which agents need model approval (`consent`). Repeat `--failed` for each failed or declined reviewer. `verify` checks the child session against the dispatched agent and reports actual models, families and review status. For completed reviews, `verify` also records a local outcome with reported finding counts by severity. |
| `skills/autopilot/scripts/policy.sh check` | Prints the current repository's base, grants and limits from your autopilot policy, never writes it, and refuses an unsafe or malformed one, `publish` without `draft_notice`, `remote-check` without `remote_check`, or `build` without `limits.builds` and `runners`. Needs `jq` |
| `skills/autopilot/scripts/run.sh <start\|allow\|use\|check\|spend\|verify\|mark\|body\|remote\|build\|pause\|resume\|status\|finish> …` | `verify` checks every commit. `mark` records the review and draft. `allow <run> publish` checks the saved preview; `open-pr.sh --autopilot` calls `use` before each write. `remote` records the queued task and checks its result. `build` checks the package and captures. `finish` requires a verified, reviewed head and all requested outputs; on a finished run it prints the report again. Needs `jq` and `flock`, and for a build GNU coreutils and `ffmpeg` or ImageMagick's `convert`. |
| `skills/comments/scripts/threads.sh <list\|reply\|resolve> … [--dry-run]` | `list [<pr>] [--all]` prints the unresolved review threads of the branch's PR (or `<pr>`), read from its base repository: thread id, state, path, line, first comment id, comments; `reply <comment-id> --body-file <f> [--pr <n>]` answers a thread; `resolve <PRRT_id>…` resolves threads, one call each. Bad input exits 2 before `gh` runs |

Tests: `bash scripts/test-suites.sh` runs all of these: `bash skills/plan/scripts/scripts.test.sh`, `bash skills/plan/scripts/routes.test.sh` (needs `jq`), `bash skills/plan/scripts/outcomes.test.sh` (needs `jq`), `bash skills/plan/scripts/handoff-state.test.sh`, `bash skills/pr-ready/scripts/open-pr.test.sh`, `bash tests/guards.test.sh` (needs `jq`), `bash skills/map/scripts/check-map.test.sh`, `bash skills/issues/scripts/issue.test.sh` (needs `jq`), `bash skills/execute/scripts/commit-guard.test.sh`, `bash skills/execute/scripts/placeholders.test.sh`, `bash skills/review/scripts/review-md.test.sh`, `bash skills/review/scripts/editors.test.sh` (needs `jq`), `bash skills/comments/scripts/threads.test.sh` (needs `jq`), `bash skills/autopilot/scripts/policy.test.sh` (needs `jq`), `bash skills/autopilot/scripts/run.test.sh` (needs `jq`, `flock` and `ffmpeg` or `convert`), `bash opencode/install.test.sh`, `bash tests/suites.test.sh` and `node --test opencode/plugins/*.test.mjs` (needs Node). The eval suite (`bash evals/run.sh`) is not a test: it calls the model and runs only by hand.

## Autopilot

`/solo:autopilot` (`@solo-autopilot` in OpenCode) takes one request through plan, tracking issue, implementation, checks, review and commits without asking you anything. It runs only when you name it, only within a policy you wrote, and pauses at any decision the policy does not name. It ends on verified local commits and pushes nothing unless you ask for a draft pull request. Every other skill keeps its questions.

Set it up by hand. Solo never writes any of this for you:

1. **Policy.** Create `~/.config/solo/autopilot.json` (or `$XDG_CONFIG_HOME/solo/autopilot.json`) outside any repository, with one `owner/name` entry per GitHub.com repository. Other hosts and conflicting `GH_HOST` or `GH_REPO` values are refused. Use a regular file owned by you and run `chmod 600` on it. Solo rejects symbolic links, files writable by other accounts, and missing or unknown fields. The grants are `plan`, `publish`, `remote-check` and `build`. `publish` needs `draft_notice`, your own words for a draft nobody has reviewed, which must not close an issue. `remote-check` needs `remote_check` with one workflow name and a list of tags. `build` needs `limits.builds` and `runners`, one command per platform as a list of an absolute path and its arguments. Leave out what you never want.

    ```json
    {
      "example/project": {
        "base": "main",
        "grants": ["plan", "publish", "remote-check", "build"],
        "limits": { "minutes": 240, "attempts": 5, "dispatches": 30, "builds": 3 },
        "draft_notice": "Unreviewed draft. Please wait for the maintainer before reviewing.",
        "remote_check": { "workflow": "smoke", "tags": ["linux"] },
        "runners": { "windows": ["/opt/game-tools/build-windows", "--profile", "release"] }
      }
    }
    ```

2. **Your standing instructions.** The policy covers only Solo's own gates. If your `CLAUDE.md`, `AGENTS.md` or host asks for your approval of a plan, an issue, a model, a commit, a push or a pull request, or for a fixed statement in its text, write an exception for autopilot into that rule yourself. Without it the run does not start and names the rule.
3. **Host permissions.** A permission prompt nobody answers leaves the run waiting. Review the actions your setup needs, including `policy.sh check`, `run.sh` (including issue creation through `create-issue.sh`), `new-change.sh`, `validate-change.sh`, agent dispatches, file edits, your check command, `git fetch`, `git add`, `git reset`, `git commit` and `verify-commits.sh`. A draft also needs `open-pr.sh`, which pushes the branch, `gh pr view` and `gh pr list`. A build runs as one long `run.sh build` call that starts your runner. OpenCode also uses `routes.sh`, `editors.sh` and `outcomes.sh`.
4. **Work tree.** Prepare a fresh branch other than the base, `main` or `master`, with no commits beyond the base and no branch of that name on `origin`. The run stays on that branch in that work tree and requires its starting revision in the history. Start and finish require a clean tree, including submodules and untracked files.

`minutes` is the time from the start or the last resume, `attempts` how often one step can be granted, `dispatches` the number of agents started, retries included, and `builds` how often your runner is started, failed and interrupted builds included. A remote check or build needs `attempts` of at least 2: Solo publishes the draft, runs the requested check before the build and updates the draft once with the results. These limits bound a run's cost only roughly, so set a spending limit with your model provider too.

**Draft pull request.** Ask for a draft and grant `plan` and `publish` in the policy. `origin` must fetch from and push to the policy's repository itself. The run publishes only its own branch and draft after every commit passes your check and the revision gets an independent review. Each grant covers one push and one draft write with the exact commands and text. The push expects the commit the run last left on origin, or no branch the first time. It excludes tags and submodules.

The run checks the grant again after pushing. If the run paused or the draft changed during the push, the branch may already be on origin. The helper stops before writing the draft. When recovering an interrupted publication, it pauses if it cannot identify its own draft from the branch history. Use a fresh branch name. A later update replaces text you edited on the draft.

The draft states that no person reviewed it, carries your `draft_notice`, lists pending work and refers to the issue without closing it. The run never merges, marks the draft ready, creates a label, folds the specs or marks the change done. Create the `type:feat`, `type:bug` and `type:chore` labels beforehand, because a missing one pauses the run. So does a branch over the 800-line limit.

**Remote check.** Ask for a draft and a remote check. The session follows the installed Helmshift skill to send only the configured workflow at the published commit. It sends no package and starts no agent session. Without the fleet tool the run pauses with the check not run. Only `succeeded` for the recorded task, commit and workflow counts. A later commit needs a new check. Before explicitly asking to resume a paused or expired run, reconcile any outstanding or uncertain task yourself. Resume abandons the pending grant but keeps spent attempts and recorded task IDs. Solo never reuses a task ID or retries automatically. The draft shows the result, not fleet details.

**Playable build.** Ask for a draft pull request and a build for one platform, and name the views to capture. The run starts only your runner, only after the verified head is on `origin` and in its draft, and stops it at the run's deadline. A later commit makes the build stale. If only the base moves during the build, a passed build still counts, but the run pauses and the head has to be verified and published again. The draft shows only passed, stale, failed or not run. The package's private location, its digest and how to launch it are printed to you when the run finishes and stay in its record, next to the captures.

You write the runner and Solo trusts it: Solo checks what it leaves, not how it got there. It must be an executable file you own, outside every repository, that neither group nor others can write, in a folder with the same limits. Links are refused, and so is a system interpreter as the command. Solo repeats this check right before each start. The runner gets your arguments plus `<commit>` and `<out-dir>`, an empty private folder, and starts in the run's work tree, which it must leave unchanged. It isn't told the views, so it reads them from the plan at that commit or from your arguments. It has to build that commit, launch the packaged build, deliver the package to a private place, fetch it back into `<out-dir>`, exit 0 and leave a `manifest.json` there:

```json
{
  "commit": "<commit>",
  "platform": "windows",
  "checks": [{ "name": "launch", "result": "passed" }],
  "captures": [{ "view": "menu", "file": "menu.png", "sha256": "<64 lowercase hex digits>" }],
  "package": { "file": "game.zip", "sha256": "<64 lowercase hex digits>", "locator": "<private location>", "launch": "Unzip and start Game.exe" }
}
```

`launch` has to be among the checks and every check has to be `passed`. Each requested view needs one capture, a complete PNG or JPEG file of its own with nothing after the image's end marker. Solo decodes it with `ffmpeg`, or with ImageMagick's `convert` when `ffmpeg` is missing, so a cut-off image fails. Every `file` is a plain file name in `<out-dir>`, and Solo hashes the bytes itself. The runner must not replace `<out-dir>`. Anything missing or different fails the build.

**Acceptance is yours.** Review the draft or the commits and, for a game, approve the appearance through `/solo:gamedev`. Then run `/solo:execute <slug>` without a group restriction to finish the `[user]` boxes and Check, and `/solo:pr-ready`, which asks before it updates or opens the pull request. Mark a draft ready on GitHub yourself.

A run pauses on an open question in the plan, a plan split into several PRs or without a `[user]` acceptance group, a review that did not run, is not independent or left a critical finding, a check that still fails after the fix attempt, a rule that reserves a step for a person, work for another machine, a changed policy, a spent limit, and a base or head that moved after it was verified. Models that need your consent are skipped. Ask to resume autopilot once you have dealt with the reason. The counters are kept, so a spent limit needs a higher one in the policy first.

If issue creation was interrupted or its result is unknown, check the repository yourself and record the issue as `Issue: owner/repo#n` in `proposal.md` before asking to resume. Solo will not retry creation. Approval covers every file in the change folder, including `.openspec.yaml`. Links and nonregular files are refused. Only ordinary task ticks keep the approval.

To keep a session going, paste the `/goal` line the run prints, in Claude Code or OpenCode:

```text
/goal Continue autopilot <run> until its state line says finished, paused or expired. End every turn by printing that line from the run's status.
```

It grants nothing. Claude Code judges the goal only by what the conversation shows, hence the printed line, and OpenCode can pause it at a round limit. Either way a new session in the same work tree picks the run up from its recorded status.

Run records, your request included, stay in `${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot/`, readable only by you. Delete a run's folder to drop it.

## Rules the plugin enforces

These are hard stops, not style advice: a gate refuses to continue until each one holds.

| Rule | Enforced in | What it means |
| --- | --- | --- |
| Evidence, not memory | investigate, planner, reviewer | Every claim about code cites `path:line`. Anything not inspected is written as `Unverified: <what>, because <why>` |
| One runnable check | plan, execute | The last task group in `tasks.md` is a command that fails if the logic breaks. Execute derives one from the repo if missing |
| Observed failure | tdd | No green step without pasting the red test's real assertion failure |
| Behavior locked first | slop, refactor | The check runs green before the first edit and after every pass; one smell class or one move per pass |
| No placeholders | execute, slop | To-do and not-implemented markers, focused tests and skips without a condition are blockers on every line the branch adds (`placeholders.sh`). A skip that takes a condition passes |
| No `ponytail:` markers | review, pr-ready | A deliberate ceiling gets its upgrade implemented, or the marker is deleted because the ceiling does not apply. `open-pr.sh` refuses a branch that adds one |
| Atomic feature slices | execute, pr-ready | One commit per task group, ordered by dependency; every commit passes lint and the check on its own (a detached worktree loop over the commits) |
| Fold, don't stack | pr-ready | Fixes go into the commit that introduced the code (`--fixup` + autosquash). No "cleanup" or "address review" commits. `open-pr.sh` refuses a `fixup!`, `squash!` or `amend!` commit left in |
| Terse conventional commits | execute | `type(scope): subject` of 50 chars or fewer, imperative; a body only when the why is not obvious |
| Ask before remote writes | pr-ready | A dry run shows the push and PR writes, and they run only on your yes and only for the commit IDs you approved; merge and repository settings ask again |
| Rebase-merge | pr-ready | Never squash: it flattens the atomic history |
| PR size limit | plan, execute, pr-ready | More than 800 changed lines (plan files, lockfiles, generated and binary files not counted) is refused at PR open unless the body has an `Oversize: <reason>` line. A plan above 800 lines is split into stacked PRs of roughly 500–800 lines, one branch each, the spec fold in the last. Each `/solo:execute` run builds one PR, then `/solo:pr-ready` opens it; the stack merges from PR 1 up |
| Repo's own stack | execute, tdd, standard | `AGENTS.md` `## Coding standard` decides runner and checks; with none, the lockfile is law. Framework questions go to Context7 |

## Install

Both hosts need Bash 4.4 or newer (macOS ships 3.2 as `/bin/bash`; `brew install bash` puts a newer one first on `PATH`), `git`, `gh` (signed in), `rg`, `jq` (the commit guard reads its hook input with it; without it the guard lets every commit through), `flock` for autopilot (its builds also need `timeout`, `sha256sum` and `stat` from GNU coreutils, and `ffmpeg` or ImageMagick's `convert`), and either OpenSpec 2.1.1 (`npm install -g @fission-ai/openspec@2.1.1`) or Node 22.20.0 or newer for `npx`.

For OpenCode V2, you also need `opencode` and `awk`. If your catalog has no Claude models, configure explicit tier mappings before running the installer:

```sh
git clone https://github.com/diblaze/solo.git
bash solo/opencode/install.sh
```

See [OpenCode](#opencode) for model mappings and recommended permissions. Run `@solo-standard` once per repo, so the skills know its runner and check command.

### Claude Code (optional)

In a Claude Code session:

```text
/plugin marketplace add diblaze/solo
/plugin install solo@diblaze
```

Then:

1. Run `/solo:standard` once per repo, so the skills know its runner and check command.
2. Under zsh, add `"env": {"CLAUDE_CODE_SHELL": "/bin/bash"}` to `~/.claude/settings.json`, so Bash tool calls run real bash.
3. Add the recommended `permissions` rules from [SECURITY.md](SECURITY.md): they deny reads of the usual secrets files and the git commands that destroy uncommitted work. Never run solo in `bypassPermissions` mode.

## OpenCode

Claude Code is not needed. Use any configured OpenCode provider by mapping Solo's model tiers in `solo-models`.

The installer writes only under `~/.config/opencode` (or `$XDG_CONFIG_HOME/opencode`) and prints every path it writes:

- every skill as `solo-<name>` in `skills/`, with its text adapted to OpenCode: absolute, single-quoted script paths, the question tool, subagent follow-ups by session ID. Load one with `@solo-plan`, `@solo-execute` and so on.
- one subagent per role in `agents/solo/`: `solo/planner`, `solo/explorer`, `solo/implementer`, `solo/reviewer`, plus the raised copies (`solo/implementer-hard`, `solo/reviewer-hard`) the larger-tier copies (`solo/implementer-opus`, `solo/implementer-fable`, `solo/planner-fable`) and the reviewer's family copies described below. Each runs with its effort as the model variant. The explorer and reviewer have the edit tool denied; they can still run shell commands.
- the commit guard as the server plugin `plugins/solo-commit-guard.js`. In Claude Code the guard turns on when `/solo:execute` loads; in OpenCode it is always on, and refuses only the commit execute forbids anyway: an approved change and its code committed on main or master. The plugin starts the guard only for a command that names `git` and then `commit`, without a console window on Windows. It uses the `bash` first on `PATH`, which must be Bash 4.4 or newer; without it, or without `jq`, the guard lets every commit through.

`skills/.solo` lists every path the installer wrote. A rerun deletes the ones the clone no longer has and leaves everything else alone: skills, agents and plugins you wrote yourself, also inside `agents/solo/`. A `solo-<name>` skill, an `agents/solo/` file or a `plugins/solo-*.js` with a name the installer uses but did not write stops the install with its path; move it away and rerun. Without `jq` on `PATH` the installer warns, since solo's scripts and its commit guard need it.

Solo records delegated attempts and completed reviews across repositories in `${XDG_STATE_HOME:-$HOME/.local/state}/solo/routing-outcomes.jsonl` (owner only). Records contain a hashed session ID, models and variants, elapsed time, and either attempt details (level, label, result and retry reason) or editor attribution and reported finding counts. No prompts, code or repository names are stored.

Run `bash ~/.config/opencode/skills/solo-plan/scripts/outcomes.sh stats` for counts by actual model. Replace `stats` with `clear` to delete the records. Add `outcomes off` to `solo-models` to stop recording. Both commands still work while recording is off.

Pick the models in `~/.config/opencode/solo-models`, one `<tier> <provider/model>` line per tier. The provider names here are placeholders:

```text
haiku  acme/claude-haiku-5-5
sonnet acme/claude-sonnet-5-5
opus   acme/claude-opus-5-5
fable  acme/claude-fable-5-2
```

The agents use the efforts medium (explorer, implementer), high and xhigh (`solo/reviewer-hard`) as model variants. Not every model has them: Haiku 4.5 and Sonnet 4.5 offer only high and max, and Opus 4.5 has no xhigh. A dispatch with a variant the model lacks fails, so for such a model pin the variant on its line, and every agent of that tier uses it: `haiku acme/claude-haiku-4-5#high`. A model with no variants at all takes `#default`, which writes the model without a variant so it runs on its own default: `haiku acme/small-model#default`. To keep the effort names instead, define them for that model in your `opencode.jsonc`, in its `variants` list (OpenCode's models docs, Variants):

```jsonc
{
  "providers": {
    "acme": {
      "models": {
        "small-model": {
          "variants": [{ "id": "medium", "settings": {} }, { "id": "high", "settings": {} }, { "id": "xhigh", "settings": {} }]
        }
      }
    }
  }
}
```

A tier without a line takes the newest `claude-<tier>-<n>` model that `opencode models` lists, when exactly one provider lists it; at two providers the installer stops and names the line to add. When that provider lists the model in several regions (`eu.`, `us.`, `global.`), add a `region <prefix>` line such as `region eu`, or set `SOLO_REGION=eu` for the run: the installer then takes the newest model of that region, even when another region has a newer one, and stops naming the candidates when the region has none. Without a region it stops when the newest model is in several regions. A provider whose model IDs carry no prefix ignores the region. `haiku`, `sonnet` and `opus` are required; add an explicit mapping before install for each required tier not found in the Claude catalog. `fable` is optional: without a model, or when its pick would stop the installer, the Fable copies are skipped, the installer names the line to add, and plan and execute say so and stay on their usual tier.

To prefer a model for specific work, add `route <role> <context> <provider/model>#<variant> [ask]` lines to `solo-models` in preference order. For example, with placeholder providers:

```text
route implementer light other/gpt-mini#low
route implementer light acme/small-model#default
route planner ui acme/big#high ask
route reviewer hard other/gpt-large#high
```

For `explorer`, `planner` and `implementer`, the context is `light`, `normal`, `hard`, `heavy` or a task label matching `[a-z][a-z0-9-]*`. A matching label takes priority over the level. `reviewer` accepts only `normal` (up to 400 changed lines) or `hard`. Without a matching route, Solo uses the usual tier.

The variant is required. Use `#default` for the model's own default. A route authorizes dispatch unless you add `ask` to require approval first. Solo always asks for a model whose ID contains `fable` or matches the `fable` line.

Rerun the installer after changing routes. It reuses an agent with the same role, model and variant, or creates `solo/<role>-<provider>-<model>-<variant>` in lowercase with other characters replaced by `-`, such as `solo/implementer-other-gpt-mini-low`. Removing a route removes its agent on reinstall if no other line needs it.

OpenCode picks reviewers from the models that edited the branch, including delegated work and inline fixes. GPT edits get a Claude reviewer, Claude edits get a GPT reviewer. Solo tries installed preferences for that family and diff size in order, then the family copy, then the default reviewer. Diffs over 400 changed lines use `hard` preferences and `-hard` fallbacks. A reviewer named for your repo always takes precedence. Map the family copies with `<family>.<tier>` lines:

```text
gpt.opus    other/gpt-5
claude.opus acme/claude-opus-4-5
```

Without a `claude.opus` line the Claude copy uses your `opus` model when it is a Claude model, else the catalog pick, skipped with a message when several providers list it. Without a `gpt.opus` line the GPT copies use your `opus` model when it is a GPT model, else they are skipped. A copy on the same model as `solo/reviewer` is skipped too, since it would only retry that model; with only Claude models mapped, that leaves `solo/reviewer` alone.

For an alias, put a family line such as `claude.opus acme/big` next to `opus acme/big`. Family lines take precedence over `claude` or `gpt` in the model ID (provider ignored). Solo reads each proposed reviewer's family from its installed description, then checks the actual agent, models and final result in the child session. Every reviewer must return `path:line: CRIT|WARN|CUT: <problem>` findings or `No findings.` Solo reviewers must also supply `Checked:` evidence. Failed, mismatched or empty reviews do not count.

Routing different task groups to both families on one branch triggers the review approval question: Solo proposes both reviewers and asks before dispatch. It also asks about unknown editors, an unknown reviewer family or overlap, including any new gap found during verification. Refusing an independence gap stops the review. Declining a guarded model or hitting a provider or model error skips every variant of that model and tries the next reviewer, unless you named one. Solo reports missing families and checks findings against the code when the reviewer and reviewing session belong to different families.

Editor records live locally in the Git common directory, keyed by branch, path and content. They survive commits and autosquash but do not travel to another clone. For a branch name, Solo prefers `origin/<base>` when available. It keeps earlier contributors when paths disappear because edits can move with a rename. Missing child records, damaged evidence and protected paths count as unknown. Outside protected directories, `.env.example` and `.env.local.example` count as templates. `openspec/` does not count as an edit.

A run that cannot resolve a required tier changes nothing.

The installer does not edit your `opencode.jsonc`. OpenCode's build agent runs shell commands without asking, so add these rules yourself: they deny reads of the usual secrets files, ask before the scripts that write locally or to GitHub and before `git push`, and block the git commands that destroy uncommitted work. The last matching rule wins.

```jsonc
{
  "permissions": [
    { "action": "read", "resource": "*.env", "effect": "deny" },
    { "action": "read", "resource": "*.env.*", "effect": "deny" },
    { "action": "read", "resource": "*secrets/*", "effect": "deny" },
    { "action": "read", "resource": "*.sops*", "effect": "deny" },
    { "action": "read", "resource": "*keys.txt", "effect": "deny" },
    { "action": "read", "resource": "*auth.json", "effect": "deny" },
    { "action": "shell", "resource": "*/scripts/new-change.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/create-issue.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/run.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/set-status.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/verify-commits.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/fold.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/open-pr.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/merge-pr.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/issue.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/issue.sh' list *", "effect": "allow" },
    { "action": "shell", "resource": "*/scripts/issue.sh' milestone list", "effect": "allow" },
    { "action": "shell", "resource": "*/scripts/threads.sh*", "effect": "ask" },
    { "action": "shell", "resource": "*/scripts/threads.sh' list *", "effect": "allow" },
    { "action": "shell", "resource": "git push *", "effect": "ask" },
    { "action": "shell", "resource": "git restore *", "effect": "ask" },
    { "action": "shell", "resource": "git stash *", "effect": "ask" },
    { "action": "shell", "resource": "git checkout -- *", "effect": "ask" },
    { "action": "shell", "resource": "git push --force *", "effect": "deny" },
    { "action": "shell", "resource": "git reset --hard *", "effect": "deny" },
    { "action": "shell", "resource": "git clean *", "effect": "deny" }
  ]
}
```

The skills quote each script path (`'<config>/skills/solo-issues/scripts/issue.sh' list`), so the `allow` rules match the quote after `.sh`; the `ask` rules match with or without it. With any shell `deny` rule in place, OpenCode refuses a command its scanner cannot analyze (an `eval`, malformed syntax) instead of asking.

## Worked example

solo changed itself so that execute hands task groups to model-fit subagents:

1. `/solo:plan Update /solo:execute to use subagents with the right model` dispatched the planner. It wrote `openspec/changes/add-execute-subagent-dispatch/` and stopped.
2. On approve, an issue was created and the change set to `Status: approved`.
3. `/solo:execute add-execute-subagent-dispatch` branched, worked the task groups, ran the check, the slop pass and the review, then committed one slice per group:
    - `feat(solo): add sonnet implementer agent`
    - `feat(solo): route execute groups to implementer`
    - `fix(solo): slop and review see untracked files` (a review finding, as its own slice)
4. `/solo:pr-ready` ran `fold.sh`, which added `docs(spec): fold add-execute-subagent-dispatch` with `Closes`, and opened the PR.
5. On the merge yes: rebase-merged, the four commits kept on `main`, the issue closed, the change archived.

## Contributing

Install the tools once: `go install github.com/evilmartians/lefthook/v2@v2.2.2`, `go install github.com/zricethezav/gitleaks/v8@v8.30.1`, plus `shellcheck` and `rg` from your package manager. Then run `lefthook install` in the clone.

- **pre-commit**: `shellcheck` on staged scripts and `gitleaks` on the staged diff. The offline suites run for changes to shell scripts, skill definitions, the handoff reference, agents, evals, `opencode/`, plugin manifests, `.github/` or `lefthook.yml`.
- **pre-push**: `shellcheck` on every script, the test suites, and `gitleaks` over the history.
- **CI** (`.github/workflows/ci.yml`) runs the same checks plus `actionlint`. If you have Claude Code, you can optionally run `claude plugin validate --strict .` locally. The coding standard is in [AGENTS.md](AGENTS.md).
- **Evals**: `bash evals/run.sh` requires Claude Code and is manual and paid. No hook or CI job runs it; `tests/guards.test.sh` fails if one does.

## Releases

[release-please](https://github.com/googleapis/release-please) reads the conventional commits on `main` and keeps one release PR open: `feat` bumps the minor version; `fix`, `perf` or `revert` the patch; a `!` breaking commit the major. `docs`, `chore`, `ci`, `test`, `refactor`, `style`, `build` or any other type alone release nothing, so a dependency bump users must get is a `fix(deps)` commit. The PR bumps `version` in `.claude-plugin/plugin.json`, `.release-please-manifest.json` and `CHANGELOG.md`.

- GitHub holds the release PR's CI run, because the PR is opened by GitHub Actions. Approve the latest held run, the one on the PR's current head: "Approve and run" on the PR, or find it with `gh run list --repo diblaze/solo --status action_required` and run `gh api -X POST repos/diblaze/solo/actions/runs/<run-id>/approve`. Then wait for `check`. Every push to `main` that updates the release PR holds a new run.
- Then merge the release PR like any other, with `/solo:pr-ready` step 6. The merge tags `solo--v<version>`, the format `claude plugin tag` writes and plugin dependency ranges resolve against, and publishes a GitHub release with that version's changelog.
- Never bump `version` by hand: `tests/guards.test.sh` fails when `plugin.json` and the release manifest disagree.
- OpenCode users run `git pull` in the clone, then rerun `bash opencode/install.sh` there.
- Claude Code users get the release with `claude plugin update solo@diblaze`, or on the marketplace's auto-update.

## License

MIT, see [LICENSE](LICENSE); third-party notices in [NOTICE](NOTICE). Security reports: see [SECURITY.md](SECURITY.md).
