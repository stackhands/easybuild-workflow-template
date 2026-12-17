# Changelog

All notable changes to this project will be documented in this file.
See [conventional commits](https://www.conventionalcommits.org/) for commit guidelines.

- - -
## [v0.2.1](https://github.com/stackhands/easybuild-workflow-template/compare/fd22b26f145b69649a21e969e95383f83dfea953..v0.2.1) - 2026-12-17

- - -

## v0.2.0 - 2026-12-17

- Replace shell wrappers in workflow rules with direct `subprocess.run` argv calls and deterministic in-process Python `tarfile` generation.
- Add stack mode (`stack.smk`), worked eOn examples, pinned hardened stackhands tool releases, Antics analytics templates, and `ttech-standards` compliance files (`.editorconfig`, `SECURITY.md`, `cog.toml`).

## v0.1.0 - 2026-12-10

- Initial release of content-addressed Snakemake workflow template for reproducible EasyBuild user prefixes on EESSI.
