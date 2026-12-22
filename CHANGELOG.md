# Changelog

All notable changes to this project will be documented in this file.
See [conventional commits](https://www.conventionalcommits.org/) for commit guidelines.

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
