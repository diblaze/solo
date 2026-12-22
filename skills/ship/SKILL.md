---
name: ship
description: Whole pipeline in one command — solo:plan (Fable only on the user's yes) → pause for approval → solo:execute (implement, check, slop, review, commit) → solo:pr-ready. Use for a change that would otherwise need watching through each gate. Stops on open questions, a failing check, or an unresolved CRIT. Does not skip approval — that pause is the point.
argument-hint: <what to build or change> | #<issue>
---

# Ship

Same gates, one invocation. Nothing here is a shortcut past a gate; it removes the typing between them.

1. `$ARGUMENTS` may be `#n` — plan reads the issue. Bug symptom rather than a change request → `/solo:investigate` first; its plan feeds step 2.
2. `/solo:plan $ARGUMENTS`. Plan writes the change in the session or dispatches the planner once, following plan step 3 for OpenCode preferences, defaults and consent. Fable requires your yes. Plan's own gate (plan step 5) is ship's pause: approve / revise / drop with the summary in the approve option's preview. Open questions that change specs or tasks are answered there; do not guess them. Revise and Drop happen at that gate: revise amends, revalidates and asks again; drop deletes the change folder, and ship stops.
3. **Approved at plan's gate** → continue without asking again. Plan's approve already created the tracking issue and set `Status: approved`.
4. `/solo:execute <slug>`. That already branches, implements, runs the check, slop pass, `/solo:review`, and commits.
5. Stop conditions inside execute — surface, do not push through:
   - check fails after the fix attempt → show output, ask
   - reviewer CRIT you cannot resolve → show it, ask
   - execute needs to change a requirement → say what and why, ask
   - review reports `no review ran` → show it, ask
   - review reports `not independent` without `(approved)` in execute or pr-ready → stop and show why
6. `/solo:pr-ready <base>` — folds the delta specs into `openspec/specs/`, archives the change, opens the PR. Print the PR URL.
   Plan split into stacked PRs (group headings tagged `(PR n, ~N lines)`) → execute and pr-ready alternate once per PR, in order: `/solo:execute <slug>` (builds the next PR's groups on its branch and stops), then `/solo:pr-ready <base>` for that PR (`<base>` = the base branch for PR 1, PR n-1's branch for PR n). Only the last PR folds the specs. Print every PR URL.

Report at the end: archived change path, the commit list (one feature slice each), check output, PR URL, anything left `Unverified:`. Total wall of text ≤ 15 lines; details are in the archived change and the PR.
