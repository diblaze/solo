# Design

## Context
E1 AGENTS.md:4 — `lefthook run pre-push --all-files` — required integration check.

E2 skills/plan/scripts/verify-commits.sh:15 `git rev-list --reverse "$base..HEAD"`, :20 `git worktree add -q --detach "$wt" HEAD`, :22 `checkout -q --force --detach "$sha"`, :23 `ignored ones (installed deps) stay` — one tree, redundant initial checkout. openspec/specs/commit-check/spec.md:9 `stop at the first failing commit`, :32 `removed on every exit`.

E3 skills/execute/SKILL.md:66 `verify-commits.sh <base> -- bash -c '<install deps> && <check>'`, :67 `Commit the status change into the last slice commit`; skills/pr-ready/SKILL.md:39 `verify-commits.sh <base>`, :47 `commits the result alone` — both callers can change the tip. skills/ship/SKILL.md:22 `execute and pr-ready alternate once per PR`.

E4 lefthook.yml:9,18 `bash skills/plan/scripts/scripts.test.sh && bash skills/plan/scripts/routes.test.sh`; .github/workflows/ci.yml:37 `bash skills/plan/scripts/scripts.test.sh` through :51 `node --test opencode/plugins/*.test.mjs` — three serial lists. AGENTS.md:6 `never in hooks or CI` excludes paid evals; tests/guards.test.sh:795 `-g '!tests/'` excludes that directory from the scan.

E5 skills/review/SKILL.md:11 `git diff --stat <ref>...HEAD`, :21 `Never count a failed, mismatched or empty result.` skills/review/scripts/editors.sh:51 `scope=(. ':(exclude)openspec')`, :265 `reviewer is not a child of this session` — attribution is not proof of diff coverage. skills/comments/SKILL.md:20 `not only the fixes`.

E6 skills/pr-ready/SKILL.md:22 `wait for its checks to pass before the merge`, :54 `push and open / stop`, :59 `merge / stop`, :60 `before each lease push`; skills/pr-ready/scripts/merge-pr.sh:36 `write gh pr merge "$n" --repo "$repo" --rebase`, :41 `git push --force-with-lease` — child push is printed, not executed. SECURITY.md:47 `which runs any check it is given, still ask`.

E7 skills/plan/scripts/scripts.test.sh:290 `main plus branch b with three commits`, :310 `-eq 2`, :336 `git worktree list`; skills/pr-ready/scripts/open-pr.test.sh:445 `Child PR retargeted`, :504 `nowrite` — offline regression fixtures. README.md:122 `Tests: ` plus `bash opencode/install.test.sh` — suite inventory.

E8 opencode/install.sh:56 `CLAUDE_SKILL_DIR`, :223 `cp -R "$d" "$out"`, :236 `body "$d/SKILL.md" | adapt "$s"`; opencode/install.test.sh:11 `"$tmp/bin/opencode"`, :19 `HOME="$(mktemp -d "$tmp/h.XXXX")"`, :355 `"$HOME/my config"` — test generated copies offline.

E9 skills/review/scripts/editors.test.sh:8 `XDG_CONFIG_HOME="$tmp/config"`, :9 `XDG_STATE_HOME="$tmp/state"`; skills/pr-ready/scripts/open-pr.test.sh:7 `tmp="$(mktemp -d)"` — isolated fixture candidates for pairing with the installer (E8).

## Goals / Non-Goals
**Goals:** Remove an unnecessary checkout, measure suite wall time, keep all required work and reduce idle time (E1–E4).

**Non-Goals:**
- Cross-run build caches or pass receipts — reconsider artifact reuse only with measured cold-build cost and repository-specific invalidation and trust rules (E2–E3).
- Delta-only review — reopen with verified full-review coverage bound to base, diff, rules and editors, plus explicit policy approval (E5).
- Batched consent, pre-approval or automatic stack writes — reopen only if the user changes consent rules; batch information instead (E6).

## Decisions
- Add `--no-checkout` to worktree creation, keep the forced checkout and clean per SHA. Pin both commit IDs before enumeration and compare again before success. Keep repository-owned dependency setup and validated native cache use inside each check; never share caller outputs or parallelize commits (E2–E3).
- Use one repo-only Bash list in `scripts/test-suites.sh`, not a worker service or arbitrary command parser. Pair only suites with independent fixtures, starting the installer alongside editor tests; wait for both statuses, label failures, settle started children on signals. `--serial` uses the same list. Keep the runner inside the paid-eval scan (E4, E7–E9).
- Use host completion notifications where available, not detached shell jobs or delegated verification. Prepare only report or PR text in memory. Move execute's verification after the status commit and PR-ready's regroup verification after any fold; do not add a pre-fold rehearsal. Preserve partial turns, earlier required gates, small-fix scope and target checks (E3, E6).
- Compare base, head and required commands again before acting; on drift stop, reverify the final range and refresh the preview. Require current CI before merge. Pass approved commit IDs into the publication helpers. Pin the pushed revision and require the approved head in the merge request. The base may still move between its final check and the merge (E3, E5–E8).

## Risks / Trade-offs
- Contention can erase gains. Require a lower median on the real suite before enabling pairs; use deterministic overlap tests rather than CI timing thresholds (E4, E7).
- Static skill tests prove instructions, not host scheduling or atomicity against concurrent remote writes (E6, E8).

## Open Questions
None.
