# Changelog

All notable changes to this project will be documented in this file.
See [conventional commits](https://www.conventionalcommits.org/) for commit guidelines.

- - -
## [v0.5.1](https://github.com/stackhands/easybuild-workflow-template/compare/316856749ba69d1b15be8a1fc88fba967e7f6a0f..v0.5.1) - 2026-12-26
#### Bug Fixes
- (**stack**) run the smoke checks one at a time - ([fe577fd](https://github.com/stackhands/easybuild-workflow-template/commit/fe577fd4e7a67cc918ea937b05da1230b44ec715)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.5.0](https://github.com/stackhands/easybuild-workflow-template/compare/567403f6f70dc60b420b8735c2ae17131836fec5..v0.5.0) - 2026-12-26
#### Features
- ![BREAKING](https://img.shields.io/badge/BREAKING-red) (**stack**) rule stack builds through eb-stack stack fill by default - ([db0b6d8](https://github.com/stackhands/easybuild-workflow-template/commit/db0b6d8dafd69d367d7be0ba8ecb2b6832f6f36a)) - [@HaoZeke](https://github.com/HaoZeke)
- (**stack**) list the entries that need a named entry - ([567403f](https://github.com/stackhands/easybuild-workflow-template/commit/567403f6f70dc60b420b8735c2ae17131836fec5)) - [@HaoZeke](https://github.com/HaoZeke)
#### Documentation
- (**stack**) put the target before --config and --configfile - ([36c43b8](https://github.com/stackhands/easybuild-workflow-template/commit/36c43b8caf389ebe76afebbae0eb7d1c77288007)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.4.0](https://github.com/stackhands/easybuild-workflow-template/compare/68a947d0503e301ef3daf4c213a143ee368d6e79..v0.4.0) - 2026-12-26
#### Features
- (**stack**) stack_fill builds the missing entries in one allocation - ([6d9f8e1](https://github.com/stackhands/easybuild-workflow-template/commit/6d9f8e18b2610e0ac6e2d60a8285ed988f26a2df)) - [@HaoZeke](https://github.com/HaoZeke)
- (**stack**) list installed members with an unverified smoke check - ([fd12d1b](https://github.com/stackhands/easybuild-workflow-template/commit/fd12d1ba9eb30e7d8c04252b1817d269d24ee116)) - [@HaoZeke](https://github.com/HaoZeke)
#### Bug Fixes
- (**stack**) decode stack-unverified stderr with surrogateescape - ([8b34f4f](https://github.com/stackhands/easybuild-workflow-template/commit/8b34f4f123417750e5180b6be813d70a894d6712)) - [@HaoZeke](https://github.com/HaoZeke)
- (**stack**) follow Python on stack input, identity and patterns - ([c733c94](https://github.com/stackhands/easybuild-workflow-template/commit/c733c94b22eb304bccd95a7841d88206dad092c9)) - [@HaoZeke](https://github.com/HaoZeke)
- (**stack**) follow Python on stack input, identity and patterns - ([fb628bd](https://github.com/stackhands/easybuild-workflow-template/commit/fb628bd70cd8d4e52309d452dcf55611fdbe47ae)) - [@HaoZeke](https://github.com/HaoZeke)
#### Documentation
- (**formal**) say how to run the formal checks - ([0c66338](https://github.com/stackhands/easybuild-workflow-template/commit/0c663385f43ac9a60d08f64eb1bfad82ceb55325)) - [@HaoZeke](https://github.com/HaoZeke)
- (**formal**) put each coverage sentence on one line - ([251f02c](https://github.com/stackhands/easybuild-workflow-template/commit/251f02c522c89eeda909ce0062365f962418f3ae)) - [@HaoZeke](https://github.com/HaoZeke)
#### Tests
- (**ci**) install the stub payload by rename - ([736559c](https://github.com/stackhands/easybuild-workflow-template/commit/736559c5397a715e7ecdd0a9bbc48555532e4d27)) - [@HaoZeke](https://github.com/HaoZeke)
- (**formal**) match Python whitespace in the target check - ([298c3ab](https://github.com/stackhands/easybuild-workflow-template/commit/298c3ab1d4be2c8567f0bfef9e477e26f725c241)) - [@HaoZeke](https://github.com/HaoZeke)
- (**formal**) repair the workflow step and stack checks - ([cefdec1](https://github.com/stackhands/easybuild-workflow-template/commit/cefdec145d9c1cb6405e3def605a8a124c4381fe)) - [@HaoZeke](https://github.com/HaoZeke)
- (**formal**) check the workflow steps with Lean and Temporal Logic of Actions - ([cee17d0](https://github.com/stackhands/easybuild-workflow-template/commit/cee17d070e432bb2e06a6b46bf0d60753ba102da)) - [@HaoZeke](https://github.com/HaoZeke)
#### Build & Packaging
- (**formal**) run the formal checks from Zig - ([73b588a](https://github.com/stackhands/easybuild-workflow-template/commit/73b588a0c39d3327aa70c8a21a3a5c98ae85c5de)) - [@HaoZeke](https://github.com/HaoZeke)
#### CI & Automation
- audit history for files at or above 1M - ([68a947d](https://github.com/stackhands/easybuild-workflow-template/commit/68a947d0503e301ef3daf4c213a143ee368d6e79)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.3.0](https://github.com/stackhands/easybuild-workflow-template/compare/6a341e59202d7ceaa01e0905bcd2fbdab12d80e4..v0.3.0) - 2026-12-22
#### Features
- fetch config.guess with the tools and place it for EasyBuild before a build - ([6a341e5](https://github.com/stackhands/easybuild-workflow-template/commit/6a341e59202d7ceaa01e0905bcd2fbdab12d80e4)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.2.5](https://github.com/stackhands/easybuild-workflow-template/compare/d7cd2f7a953277af7eaf69ede12bb10e4bdb9726..v0.2.5) - 2026-12-22
#### Bug Fixes
- (**env**) pin the Slurm executor plugins beside snakemake 8.25.5 - ([a94dd43](https://github.com/stackhands/easybuild-workflow-template/commit/a94dd43946f245c92535b2e6aceb24aa113902c3)) - [@HaoZeke](https://github.com/HaoZeke)
- (**env**) pin the Slurm executor plugins beside snakemake 8.25.5 - ([8d41666](https://github.com/stackhands/easybuild-workflow-template/commit/8d41666a8f01ac8ce698c2f3843f5805d7224956)) - [@HaoZeke](https://github.com/HaoZeke)
- (**tools**) pin eb-stack 0.19.0 - ([d7cd2f7](https://github.com/stackhands/easybuild-workflow-template/commit/d7cd2f7a953277af7eaf69ede12bb10e4bdb9726)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.2.4](https://github.com/stackhands/easybuild-workflow-template/compare/7a77d9aaf4e15ebaef2b193aacb714e5e84f71aa..v0.2.4) - 2026-12-22
#### Bug Fixes
- (**tools**) pin eb-local 3.17.2 again - ([7a77d9a](https://github.com/stackhands/easybuild-workflow-template/commit/7a77d9aaf4e15ebaef2b193aacb714e5e84f71aa)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.2.3](https://github.com/stackhands/easybuild-workflow-template/compare/fc5891684fdb6939381c8e5430ff08f4e2caae67..v0.2.3) - 2026-12-22
#### Bug Fixes
- (**tools**) pin eb-local 3.17.4, eb-stack 0.18.1 and the 2026-12-21 patch releases - ([fc58916](https://github.com/stackhands/easybuild-workflow-template/commit/fc5891684fdb6939381c8e5430ff08f4e2caae67)) - [@HaoZeke](https://github.com/HaoZeke)

- - -

## [v0.2.2](https://github.com/stackhands/easybuild-workflow-template/compare/v0.2.1..v0.2.2) - 2026-12-19

### Security
- Verify installed tool binaries in `tools.smk` against their stamped SHA-256 digests and `tools.yaml` pins before execution, refusing symlinks, malformed stamps, or tampered binaries unless `WORKFLOW_ALLOW_UNPINNED_TOOLS=1` is explicitly set for stub tests.
- Harden archive extraction, deterministic tarball creation, path containment checks, and subprocess invocation across `Snakefile`, `maintain.smk`, `stack.smk`, `tools.smk`, and `scripts/stack.py`.
- Harden `.github/workflows/ci.yml` with pinned action SHAs, least-privilege permissions, and tamper-rejection E2E verification.

## [v0.2.1](https://github.com/stackhands/easybuild-workflow-template/compare/fd22b26f145b69649a21e969e95383f83dfea953..v0.2.1) - 2026-12-17

- Pin the workflow tools to the published releases: eb-local 3.17.2, eessi-arch-guard 0.7.1, eb-keep-logs 0.7.1, eb-staged-rebuild 3.6.1, and eb-stack 0.17.1.

## v0.2.0 - 2026-12-17

- Replace shell wrappers in workflow rules with direct `subprocess.run` argv calls and deterministic in-process Python `tarfile` generation.
- Add stack mode (`stack.smk`), worked eOn examples, pinned hardened stackhands tool releases, Antics analytics templates, and `ttech-standards` compliance files (`.editorconfig`, `SECURITY.md`, `cog.toml`).

## v0.1.0 - 2026-12-10

- Initial release of content-addressed Snakemake workflow template for reproducible EasyBuild user prefixes on EESSI.
