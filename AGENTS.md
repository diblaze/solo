## Coding standard
- Stack: Claude Code plugin — markdown skills (`skills/*/SKILL.md`), agents (`agents/*.md`) and bash scripts (`skills/*/scripts/*.sh`). Manifests in `.claude-plugin/`.
- Package manager: none. Tools: `bash`, `git`, `gh`, `rg`, `shellcheck`, `gitleaks`, `lefthook`.
- Check: `lefthook run pre-push --all-files` — must be green before a PR. CI: `.github/workflows/ci.yml` runs the same plus actionlint and `claude plugin validate --strict`.
- Lint: `shellcheck -S warning` on every `*.sh`; `gitleaks` with `.gitleaks.toml` (default rules plus private IPs and home paths).
- Tests: `bash skills/plan/scripts/scripts.test.sh`, `bash skills/plan/scripts/routes.test.sh` (needs `jq`), `bash skills/plan/scripts/outcomes.test.sh` (needs `jq`), `bash skills/pr-ready/scripts/open-pr.test.sh`, `bash tests/guards.test.sh`, `bash skills/map/scripts/check-map.test.sh`, `bash skills/issues/scripts/issue.test.sh` (needs `jq`), `bash skills/execute/scripts/commit-guard.test.sh`, `bash skills/execute/scripts/placeholders.test.sh`, `bash skills/comments/scripts/threads.test.sh` (needs `jq`), `bash skills/review/scripts/review-md.test.sh`, `bash skills/review/scripts/editors.test.sh` (needs `jq`), `bash skills/autopilot/scripts/policy.test.sh` (needs `jq`), `bash skills/autopilot/scripts/run.test.sh` (needs `jq`, `flock`, GNU coreutils and `ffmpeg` or ImageMagick `convert`), `bash opencode/install.test.sh`, `node --test opencode/plugins/*.test.mjs` (needs Node). `bash evals/run.sh` is manual and paid (model calls); never in hooks or CI. Throwaway git repos in `mktemp -d`, stubs on `PATH` for `openspec`, `npx` and `gh`, and `unset GIT_DIR …` at the top of any harness that makes its own repo.
- Style: scripts use `set -euo pipefail`, `rg` (never grep) and quoted paths; shared checks live in `skills/plan/scripts/common.sh`.
- Language: code, commits and docs English.
- Tracking: GitHub Issues. Issue types `Bug|Feature|Task` on issues, labels `type:bug|feat|chore` on PRs. The last slice commit carries `Refs owner/repo#n`; the spec-fold commit carries `Closes owner/repo#n`.
- Don't: hand-edit `version` in `.claude-plugin/plugin.json` (release-please bumps it).
- Don't: commit personal names, domains, hostnames, private IPs or home-directory paths — in files, commit messages, issues or PRs. Exception: the copyright and attribution lines a license requires, in `NOTICE` and the derived file's header.

## Map
| Directory | Purpose |
| --- | --- |
| agents/ | Subagent definitions: planner, explorer, implementer, reviewer |
| evals/ | Trigger-accuracy eval cases, one per skill; run.sh spends model usage |
| opencode/ | `install.sh` installs the skills, agents and `plugins/` (the commit guard) into OpenCode; `install.test.sh` tests it |
| openspec/ | OpenSpec living specs and archived changes (the spec tool owns it) |
| [skills/](skills/AGENTS.md) | One folder per `/solo:*` skill, with the shared change scripts |
| [skills/plan/scripts/](skills/plan/scripts/AGENTS.md) | OpenSpec change scripts, shared `common.sh` and `handoff-state.sh` for machine handoffs (test: `bash skills/plan/scripts/handoff-state.test.sh`) |
| [skills/pr-ready/scripts/](skills/pr-ready/scripts/AGENTS.md) | Fold the specs, push and open the PR |
| tests/ | `guards.test.sh`, static checks on skill and agent text |
