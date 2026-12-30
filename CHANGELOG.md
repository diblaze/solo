# Changelog

## [3.1.0](https://github.com/diblaze/solo/compare/solo--v3.0.1...solo--v3.1.0) (2026-12-30)


### Features

* **autopilot:** publish verified drafts ([04fb585](https://github.com/diblaze/solo/commit/04fb58501d29347a788d0569efdbe73bbaaa55c9))
* **autopilot:** run through verified local commits ([08a7d0f](https://github.com/diblaze/solo/commit/08a7d0fa4317dae99aab53630cf81825e3ddf036))
* **autopilot:** verify private playable builds ([1625a7c](https://github.com/diblaze/solo/commit/1625a7c5629e10ef25099203cf35c929d01ec21c))
* **autopilot:** verify remote fleet checks ([ff00665](https://github.com/diblaze/solo/commit/ff006653501e3058b15c908be34bebe89004c7a3))
* **pr-ready:** support draft-only updates ([c53effb](https://github.com/diblaze/solo/commit/c53effb8a6523a68d781001368130aaa0247cf3e))

## [3.0.1](https://github.com/diblaze/solo/compare/solo--v3.0.0...solo--v3.0.1) (2026-12-29)


### Bug Fixes

* **opencode:** start commit guard only for commits ([dcbe4b2](https://github.com/diblaze/solo/commit/dcbe4b2b72535384748ff83d481434f227b17dd9))

## [3.0.0](https://github.com/diblaze/solo/compare/solo--v2.13.0...solo--v3.0.0) (2026-12-27)


### ⚠ BREAKING CHANGES

* **pr-ready:** open and merge writes require --base-id and --head-id. Automatic merge requires both branches in the same repository.

### Features

* **checks:** require current verification results ([29b25ff](https://github.com/diblaze/solo/commit/29b25ff44088e7d5b22914f2d2337676be745f32))


### Bug Fixes

* **pr-ready:** pin approved publication targets ([b38e243](https://github.com/diblaze/solo/commit/b38e2432c89ce8b823452989460484afb6d18ef8))


### Performance Improvements

* **checks:** run offline suites in pairs ([cde00a1](https://github.com/diblaze/solo/commit/cde00a1e8f5f9bd58db44d47cf2e30491c94a4ec))
* **plan:** verify a fixed commit range once ([6b5bb82](https://github.com/diblaze/solo/commit/6b5bb82ab49aeb32521e3f94f92ab8196b065b6e))

## [2.13.0](https://github.com/diblaze/solo/compare/solo--v2.12.0...solo--v2.13.0) (2026-12-25)


### Features

* **appdev:** route app work across machines ([e1ea855](https://github.com/diblaze/solo/commit/e1ea855493b70c45a17110ad9629509facbb489d))
* **execute:** record local implementer outcomes ([e9a4839](https://github.com/diblaze/solo/commit/e9a483903902037725497fce6f9d96a7baf9f108))
* **gamedev:** coordinate playtests across machines ([0c8e69f](https://github.com/diblaze/solo/commit/0c8e69f81101f9a3bbe642c487fbf840f0d7eb9e))
* **plan:** show and clear local outcome counts ([ea4da98](https://github.com/diblaze/solo/commit/ea4da98ce9ce194636c68ea75e57d9405b16998c))
* **plan:** verify cross-machine handoffs ([9b624c3](https://github.com/diblaze/solo/commit/9b624c3578e7d6ce3aa60c53deadc9bba3f73e2b))
* **plan:** verify LFS content at handoff ([3295aa4](https://github.com/diblaze/solo/commit/3295aa4a08103c69317717022c48aedfe1fc39c6))
* **review:** record verified finding counts ([6fb6656](https://github.com/diblaze/solo/commit/6fb66563ba8692c41e56c299afbe17457827a462))

## [2.12.0](https://github.com/diblaze/solo/compare/solo--v2.11.0...solo--v2.12.0) (2026-12-24)


### Features

* **opencode:** install agents for model routes ([fd2ae67](https://github.com/diblaze/solo/commit/fd2ae67f07795725b3769be2f955ffc079df5cda))
* **plan:** pick models by task and preference ([1b03fab](https://github.com/diblaze/solo/commit/1b03fab261f4db8c24678b783d97cdbed68306f4))
* **review:** prefer eligible routed reviewers ([e84b599](https://github.com/diblaze/solo/commit/e84b599d554e59229b65642558a5deadcc3a1c7d))
* **review:** record OpenCode editor evidence ([ba495b5](https://github.com/diblaze/solo/commit/ba495b53c26b4869ea6e4d16098b12510693021d))
* **review:** route reviews by actual editors ([a4ddd67](https://github.com/diblaze/solo/commit/a4ddd67d73a9c818aad05c6ee15962800d104fb4))
* **skills:** route work and bound escalation ([058d1c5](https://github.com/diblaze/solo/commit/058d1c5036a45f334d56b304eb5b7df250cb96a4))

## [2.11.0](https://github.com/diblaze/solo/compare/solo--v2.10.0...solo--v2.11.0) (2026-12-22)


### Features

* **agents:** add effort tiers and raises ([40b4d1d](https://github.com/diblaze/solo/commit/40b4d1d6497694b3060663b69687796725a49a9b))
* **comments:** ask after three fix rounds ([d9bc856](https://github.com/diblaze/solo/commit/d9bc8568b9590f4f90d65871bf2df709624c72b5))
* **execute:** scan only added lines for placeholders ([cad5860](https://github.com/diblaze/solo/commit/cad5860f1a4b4d5a87ceae1a98ee1a6e8fb48b9e))
* **opencode:** add commit guard plugin ([1c755f3](https://github.com/diblaze/solo/commit/1c755f33ea058b6722a8472e52ca8dfe861735ce))
* **opencode:** add installer for skills and agents ([d4c6866](https://github.com/diblaze/solo/commit/d4c68668f06dcfd2153e179a897faeec23ceb193))
* **plan:** plan summary in approval preview ([491a01c](https://github.com/diblaze/solo/commit/491a01c7520ddeb3de6f71731713d312d726a49b))
* **pr-ready:** refuse fixups and ceiling markers ([07ad651](https://github.com/diblaze/solo/commit/07ad651869fc50c4fb9359f944afb6c49445f56b))
* **reviewer:** list bug class sites, check first ([bb1c1e6](https://github.com/diblaze/solo/commit/bb1c1e6504b86c32a404bc30b37b4e5c184f5192))
* **review:** review on the other model family ([3d49c3a](https://github.com/diblaze/solo/commit/3d49c3a7b268c27dcdc26d7a7b151a2681403ce2))
* **skills:** add stop rules to build skills ([146c547](https://github.com/diblaze/solo/commit/146c5471ac565cf453478d5a9f0a5d83b1e73de2))
* **skills:** name OpenCode agents for raises ([1aed9e7](https://github.com/diblaze/solo/commit/1aed9e702db89b6faa252ebbc2df0e57540e8f81))


### Bug Fixes

* **execute:** parse quotes and heredocs in guard ([934355d](https://github.com/diblaze/solo/commit/934355dd199509d2792007bfb13cfd04021df03b))
* **map:** skip tilde and longer fences ([420ff6b](https://github.com/diblaze/solo/commit/420ff6b8864ba71628b0f769e51370f55f672de4))
* **scripts:** refuse shells older than Bash 4.4 ([9edda87](https://github.com/diblaze/solo/commit/9edda87c34990a87ed01f891828121b8c0c55e82))

## [2.10.0](https://github.com/diblaze/solo/compare/solo--v2.9.1...solo--v2.10.0) (2026-12-06)


### Features

* **plan:** split large changes into stacked PRs ([6cd7983](https://github.com/diblaze/solo/commit/6cd7983d9344869a0355738502ad6dfba57a7845))
* **pr-ready:** add a small-fix lane for one-commit fixes ([b66513a](https://github.com/diblaze/solo/commit/b66513a371e3b9c1eb81f66ccbc078a0b5c9840a))
* **pr-ready:** refuse PRs over 800 changed lines ([5183fa8](https://github.com/diblaze/solo/commit/5183fa8adbcb889c78ce748ef448fcf5b5808f91))

## [2.9.1](https://github.com/diblaze/solo/compare/solo--v2.9.0...solo--v2.9.1) (2026-11-20)


### Bug Fixes

* **deps:** bump OpenSpec CLI to 2.1.1 ([7789dcc](https://github.com/diblaze/solo/commit/7789dccff59399adb6957674a74213a13eea4281))
