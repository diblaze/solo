# Tasks

## 1. Start clean verification at the first required commit (PR 1, ~65 lines)
- [x] 1.1 Extend `skills/plan/scripts/scripts.test.sh::stable_range` for "Range remains current": log actual checked IDs on two runs and trace one materialization per commit, no initial tip checkout (E2, E7).
- [x] 1.2 Add `skills/plan/scripts/scripts.test.sh::range_errors` for "Range becomes stale" and "Invalid starting point": move/delete refs only in fixture repos; assert diagnostics, cleanup and no false success (E7).
- [x] 1.3 Pin and recheck endpoints and suppress initial checkout in `skills/plan/scripts/verify-commits.sh`; preserve argv, ordering, first failure and cleanup. Update `README.md` verifier row (E2–E3); verify: `bash skills/plan/scripts/scripts.test.sh`.

## 2. Run independent Solo suites in bounded pairs (PR 1, ~325 lines)
- [x] 2.1 Add `tests/suites.test.sh::coverage` for "Same coverage in both modes" and "Unsupported mode": stub suite launchers, compare invocations with the existing 15 commands plus this test, use a bounded barrier and counters, assert both hooks and CI call the runner (E4, E7).
- [x] 2.2 Add `tests/suites.test.sh::failures` for "A suite fails" and "Interrupted batch": inject each side, both, serial, missing tool and termination; assert diagnostics, no outstanding jobs or later launches (E4).
- [x] 2.3 Implement `scripts/test-suites.sh` with paired and `--serial` modes; document in `README.md`. Replace only test commands in `lefthook.yml` and `.github/workflows/ci.yml`, preserving triggers, lint, scans and validation (E1, E4); verify: `bash tests/suites.test.sh`.
- [x] 2.4 Benchmark on the same unchanged tree: alternate `time bash scripts/test-suites.sh --serial` and `time bash scripts/test-suites.sh` three times each. Report raw times, medians and identical successful coverage. Stop and rebalance or reconsider if paired median is not lower (E4, E7, E9).
  All six runs passed the same 16 suites on the development tree before the final review fixes, using direct Node and jq binaries. Serial: 105.666, 108.297, 109.079 seconds (median 108.297). Paired: 71.027, 63.354, 70.821 seconds (median 70.821).

## 3. Use verification time without advancing the gate (PR 2, ~80 lines)
- [x] 3.1 Add `opencode/install.test.sh::background_gate` for "Report prepared while checking", "No reliable background completion" and "No current success"; assert instructions in source and temporary generated skills, including quoted paths and installed verifier parity (E3, E8).
- [x] 3.2 Add `opencode/install.test.sh::final_gate` for "History changes after verification", "Merge evidence incomplete" and "Separate decisions on verified work"; assert source and generated ordering, full review, dry runs and distinct consent (E5–E8).
- [x] 3.3 Update `skills/execute/SKILL.md` steps 10–11 and `skills/pr-ready/SKILL.md` sections 3–6: place range checks after final edits, overlap only read-only prep, wait for current success, show results with each existing decision and block stale writes. Document in `README.md` (E2–E6); verify: `bash opencode/install.test.sh && bash tests/guards.test.sh` with no live install.

## 4. Bind publication to the approved commits (PR 2, ~400 lines)
- [x] 4.1 Require approved base and head IDs on writes in the open and merge helpers. Test "Publication range changed", "Merge range changed", "Head replaced after preflight" and unchanged dry runs with `bash skills/pr-ready/scripts/open-pr.test.sh`.
- [x] 4.2 Use the full base ref for review and publication. Cover "Child PR retargeted" and "Failed merge leaves children untouched" with `bash skills/pr-ready/scripts/open-pr.test.sh`. Check same-named tags with `bash skills/review/scripts/review-md.test.sh` and `bash opencode/install.test.sh`.
- [x] 4.3 Check the publication destination and refuse unsafe merge cleanup. Cover "Fetch and push repositories differ", "Another fork owns the same branch name", "Multiple push destinations" and "Head repository differs or is unknown" with `bash skills/pr-ready/scripts/open-pr.test.sh`.

## 5. Check (PR 2, ~0 lines)
- [x] 5.1 `lefthook run pre-push --all-files` (E1).
