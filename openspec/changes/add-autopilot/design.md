# Design

## Context
- E1 `skills/ship/SKILL.md:3` — "Does not skip approval — that pause is the point." — ship stays attended; the unattended mode cannot be a ship option.
- E2 `skills/plan/SKILL.md:22` — "Gate: AskUserQuestion with a one-line question and the options approve / revise / drop" … "On approve: `${CLAUDE_SKILL_DIR}/scripts/create-issue.sh <slug>`" … "Nothing else edits until then." — first question a run has to answer.
- E3 `skills/pr-ready/SKILL.md:64` — "Run the freshness check, then AskUserQuestion: push and open / stop. Continue only on yes" — second question; the dry run, both IDs and `open-pr.sh` are reused as they are.
- E4 `skills/pr-ready/scripts/open-pr.sh:172` — `create=(gh pr create --base "$base" --head "$head" --title "$title" --body-file "$body" --label "$label" --assignee @me)` — no draft option.
- E5 `skills/pr-ready/scripts/open-pr.sh:154` — `n="$(gh pr list --head "$branch" --limit 1000 --json number,headRepository,headRepositoryOwner \` — the existing-PR lookup does not read the draft state.
- E6 `skills/pr-ready/scripts/open-pr.sh:157` — `{ write git push -q --force-with-lease origin "$head_now:refs/heads/$branch" 2>&1 >&3 | redact; } 3>&1` — pushes only the approved ID, with a lease; `:54` refuses `fixup!` commits.
- E7 `skills/pr-ready/scripts/merge-pr.sh:35` — `[ "$draft" != true ] || die "PR #$n is a draft; mark it ready first"` — a draft cannot be merged by Solo.
- E8 `skills/pr-ready/scripts/fold.sh:20,23` — "fold.sh: unticked tasks above" / `rg -q '^Status: done$'` — an open task box blocks the fold.
- E9 `skills/execute/SKILL.md:24` — "On `main`/`master` → branch first: `git switch -c <type>/<slug>`" … "If the caller names task groups, implement, tick and commit only those" … "At the first open group assigned to another machine, pause before it and report"; `:68` — "On a partial turn: no `done`, no fold, no `/solo:pr-ready`."
- E10 `skills/ship/SKILL.md:16,20` — "check fails after the fix attempt → show output, ask" … "review reports `not independent` without `(approved)` … → stop and show why" — the stops a run turns into pauses.
- E11 `skills/execute/SKILL.md:43` — "`ask: true` → AskUserQuestion and wait for yes before dispatch (Fable, the largest tier's model or a marked preference)"; `:42` — "Never ask again and never dispatch a declined or failed model" — a declined model already has a path that goes on.
- E12 `skills/gamedev/SKILL.md:13` — "Give user appearance approval and required platform checks their own task boxes."; `:47` — "Accept only play and captures from the game running at the returned commit" … "no mock-up or generated image counts"; `:53` — "Neither a passing check nor a model's assessment counts as approval."
- E13 `skills/plan/references/handoff.md:6` — "The user copies text between sessions. Work locally only: never connect to, probe, configure or install anything on the other machine."; `:10` — "After the first handoff, no machine may rewrite pushed commits until the final pr-ready gate."
- E14 `skills/plan/scripts/verify-commits.sh:34,37` — `echo "ok $(git log -1 --format='%H %s' "$sha")"` / "stale range" — per-commit verification of a fixed range, reused.
- E15 `skills/plan/scripts/outcomes.sh:8` — `log="${XDG_STATE_HOME:-$HOME/.local/state}/solo/routing-outcomes.jsonl"` — where Solo keeps private local state; it and `routes.sh` already need `jq`.
- E16 `opencode/install.sh:220-238` — `for d in "$repo"/skills/*/; do` … `printf -- '---\nname: solo-%s\ndescription: %s\n---\n'` — every skill folder is installed, tests stripped, frontmatter reduced to name and description: a new skill needs no installer change, and a folder without `SKILL.md` breaks it.
- E17 `tests/guards.test.sh:692,706` — `declare -A READONLY=(` / "allowed-tools is not exactly" — a skill may pre-approve only listed read-only calls; `:757` "no trigger case for $s"; `:772,782` boundary and chaining pairs.
- E18 `tests/suites.test.sh:30-31` — `for ((i = 0; ${#seen[@]} % PEERS && i < 200; i++))` / "no peer for $cmd" — the runner test needs an even suite count; `scripts/test-suites.sh:13-22` lists the pairs.
- E19 Registries: `README.md:7,119`, `skills/AGENTS.md:10`, `AGENTS.md:6`, `evals/run.sh:3`, `.claude-plugin/plugin.json:4`, `.claude-plugin/marketplace.json:9`, `skills/pr-ready/scripts/AGENTS.md:11`.
- E20 Helmshift, local sibling checkout at `ed98ed0` (not part of this repository): `src/ship.rs:39` — `bail!("ships currently require Linux")`; `src/hub/fleet.rs:34-36` — `const MAX_ARTIFACTS: usize = 4;` / `const MAX_ARTIFACT_BYTES: usize = 256 * 1024;` / `["txt", "log", "xml", "json", "png"]`, the byte limit is a total (`:1462`); `:55` — `Succeeded,`; `skills/helmshift/SKILL.md:26` — "If the remote is ambiguous or the commit isn't published, stop. Don't push, fetch, or change the checkout to make delegation work."; `:30` — "A timeout or lost task isn't a pass. Don't resubmit automatically."; `:33` — "Spawn an agent only for work the user authorized".
- E21 Keep-working commands, two hosts that differ. OpenCode 2.6.7 as installed, verified in the main session and not re-run here: built-in usage `/goal <objective> | pause | resume | clear`; it can pause at a round limit. Claude Code (code.claude.com/docs/en/goal, read 2026-12-29): "A goal doesn't change your permission mode."; its evaluator "does not call tools, so it can only judge what Claude has already surfaced in the conversation"; a goal is cleared by errors the user has to fix. Nothing here may rest on either host's evaluator.
- E22 `openspec/specs/workflow-guards/spec.md:9`, `openspec/specs/machine-handoff/spec.md:131`, `openspec/specs/game-development/spec.md:90`, `openspec/specs/pr-merge/spec.md:40`, `openspec/specs/pr-open/spec.md:34` ("Missing type label is created first") — the living requirements this change touches or relies on.
- E23 The user's standing instructions outside this repository (not quoted, not edited): explicit plan approval before an issue or code, a separate question before each push and merge, consent per machine, one work tree per branch with no branch switching in a checkout, and a fixed pull request disclosure saying a person reviewed all code.
- E24 `AGENTS.md:4` — "Check: `lefthook run pre-push --all-files` — must be green before a PR." — the runnable check.

## Goals / Non-Goals
**Goals:**
- One request, no question, to a verified draft pull request and the outputs it asked for; a requested playable build counts only when the package itself was launched, fetched and matched.
- Every decision traceable to a user-written policy and a recorded run; a missing permission, exception or output pauses or refuses.
- No edit to another skill's text, the installer, Helmshift, a game repository, any instruction file or any host permission.

**Non-Goals:**
- Solo writing or proposing edits to the autopilot exceptions in a standing instruction — never; they are the owner's to write.
- Stacked autopilot plans — reopen when a real request pauses at "Stacked plan pauses".
- Implementation turns on another machine (fleet agent sessions) — reopen when the user asks and a session profile exists for that platform.
- A currency spend cap — reopen when a host exposes session cost to scripts.
- Solo marking a pull request ready, or an accept command — reopen if marking it on the forge proves too easy to forget.
- Creating a missing type label or its branch and work tree for the run — reopen when runs keep pausing on it.
- Consent for guarded models inside a run — reopen when a run pauses because every unguarded pick failed.
- Packages or non-Linux builds through Helmshift — reopen when it carries large artifacts and other ships (E20).
- Unattended small-fix lane, review-thread handling, merge, release — out by request.

## Decisions
- New skill, not a ship option — ship's promise and its evals stay as they are (E1). Lost: `ship --unattended`.
- Substitution in autopilot's own text: where a chained skill asks, the run calls `run.sh allow <run> <step>`; exit 0 is the yes for that step only, exit 3 means refused and paused. No other skill's text changes, so their guards hold (E2, E3, E17). Lost: editing each skill with an autopilot branch.
- Policy at `${XDG_CONFIG_HOME:-$HOME/.config}/solo/autopilot.json`, strict (`jq`, E15): per `owner/name` a `base`, `grants` from `plan`, `publish`, `build`, `remote-check`, `limits` (`minutes`, `attempts`, `dispatches`, `builds`), `draft_notice`, `runners` (platform → argument list) and `remote_check` (`workflow`, `tags`). PR 1 knows `plan` and the first three limits; later PRs add the rest, so an older install refuses a newer policy. Lost: a file in the repository (the run could widen its own permissions), environment variables (no record).
- The policy permits Solo's own gates and nothing else. Before `run.sh start` the session reads every instruction in force and, for each step the requested outputs need (plan approval and issue, push and draft, the notice in place of a review statement, each machine a runner or remote check reaches, host permission for the commands), requires either no rule or an exception for autopilot inside that rule, written by its owner. Missing → no start, the rule and the blocked step named. Solo never edits an instruction file or a permission setting and never reads the policy as that exception (E23). `draft_notice` only supplies the wording such an exception allows. Lost: treating the policy as the user's override.
- `run.sh start` refuses the base branch, a detached checkout, changed tracked files, a branch ahead of the base and a branch origin already holds; it records the work tree and branch, and every later command compares both. The user or the requesting session prepares the work tree first; execute's own `git switch -c` never fires (E9, E23). Lost: the run creating its branch.
- Outputs are flags of `start`: `--output draft`, `--output build:<platform>` with `--views <a,b>`, `--output remote-check`; none means the run ends on verified commits. `start` refuses an output whose grant, runner or prerequisite is missing; `finish` exits 3 and pauses unless each output holds for the published head. Lost: inferring outputs from the plan at the end.
- The grant is the explicit autopilot request plus the policy; `start` records it with the policy's digest and asks nothing.
- Run state in `${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot/<run>/` (E15); one state line, `autopilot <run>: <running|paused|finished|expired> step=<step>`, is what a session, a new session and a keep-working objective all read. The objective shown to the user ends on that line and suits both hosts; after a goal pauses, clears or hits its round limit, `status` is the way back (E21).
- Plan approval by grant needs: validation passes, `## Open Questions` empty, no `(PR n,` tag, a `[user]` group with an open box. The run helper records an issue attempt before invoking the existing issue helper for the validated repository. It binds approval to the resulting plan content except for ordinary task ticks. Recovery rechecks permissions and scope, and leaves uncertain issue results for a person to reconcile. Execute is then called with every other group named, which makes it a partial turn: no `done`, no fold (E9).
- Three independent locks keep the draft pending: the open `[user]` box blocks `done` and the fold (E8), the draft state blocks Solo's merge (E7), and only a person marks it ready on the forge; `--draft` refuses to update a pull request that is no longer a draft (E5). Acceptance is the ordinary attended `/solo:execute` and `/solo:pr-ready`. Lost: a `--ready` option.
- Publication follows pr-ready sections 1 to 3 and 5 with `--draft`; section 4 is skipped. `run.sh verify` wraps `verify-commits.sh` and records the pair. `allow publish` takes the IDs, the body file and the dry run's output, and grants only when the pair is the verified one, a review is recorded, the body holds what `run.sh body` prints and no `Closes` line, and every listed write is the lease push of that head to the run's branch, the draft create for it, or an edit of the pull request the run recorded. A `gh label create` (E22) or any other write refuses (E3, E6, E14).
- Order around the published revision: verify, publish the draft at H, build and remote check at H, update the body at H. A fix folds, verifies and lease-updates to H′ (E6), and outputs accepted for H are stale by comparing IDs. The runner and the remote check return no commits, so the no-rewrite rule (E13) protects no one here.
- Runner contract: the policy's argument list for the platform plus `<commit> <out-dir>`, under `timeout` for the minutes left. It builds, launches the packaged build, delivers the package privately, fetches it back into `<out-dir>` and writes `manifest.json`: `commit`, `platform`, `checks[{name,result}]` with `launch`, `captures[{view,file,sha256}]`, `package{file,sha256,locator,launch}`. `run.sh build` hashes the fetched bytes and the captures itself. The runner owns the platform and the delivery; Helmshift can do neither (E20).
- Helmshift carries the named check only, by its own installed skill; `run.sh remote <run> <task> <commit> <workflow> <status>` takes the values the session read and passes only `succeeded` (E20). Lost: parsing its replies in bash.
- No `allowed-tools` on the skill (E17): prompts are the host's permission setup, which stays the user's. A prompt nobody answers leaves the run waiting.
- Two new suites, `policy.test.sh` and `run.test.sh`, land in one commit (E18); later groups extend them. Fakes: stub `gh`, a local bare origin, a fake runner, temporary config and state directories.

## Risks / Trade-offs
- The substitution and the standing-rule check are text: scripts cannot stop a session that skips `run.sh allow` or misreads an instruction. Held by guard cases, `open-pr.sh`'s own refusals and a grant bound to verified IDs and listed writes.
- A session with file access could edit the policy before a run starts; the digest only catches edits during one. Left to host permissions and the skill's rule.
- The review mark is what the session reports; only OpenCode can verify the reviewer's session.
- The runner is trusted: `run.sh` proves the fetched bytes match the digest, not where they came from.
- A repository without its type label pauses at publication until a person creates it.
- Acceptance repeats the slop and review passes of pr-ready. Accepted: it is the existing gate.
- Minutes and dispatches approximate spend; a provider-side budget is the real cap.
- PR 1 is one group near the size limit, because a skill folder cannot land without its skill, eval case and registries (E16, E17).

## Approved choices
Start without a second confirmation. Check standing exceptions directly in the applicable instructions. Limit time, attempts, agent dispatches and builds; monetary limits stay with the provider.

## Open Questions
