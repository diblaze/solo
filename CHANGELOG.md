# Changelog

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
