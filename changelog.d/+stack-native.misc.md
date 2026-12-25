The stack manifest is expanded, hashed and reported by the Zig stack tool.
`scripts/stack.py` is removed.
Stack mode needs Zig 0.17.1 on `PATH`.
Pixi supplies Python and Snakemake, and Zig 0.17.1 comes from `PATH`.
`pixi run build stack` runs the Snakemake rule `stack`, and that rule needs Zig 0.17.1 on `PATH` or a `WORKFLOW_STACK` binary.
Snakefile runs `zig build stack` when `zig-out/bin/stack` is absent, and `WORKFLOW_STACK` names another binary.
The stack load report writes input_hashes as ordered [path, digest] pairs in insertion order.
A prefix whose home directory starts with `~` reports `Could not determine home directory.`
An embedded null byte in a prefix or a resolved path reports `embedded null byte`.
`resolve` follows links the way `pathlib.Path.resolve` does and returns a dangling target.
A symlink loop reports `Symlink loop from` the Python repr of the path.
A path component longer than NAME_MAX is treated as absent.
Robot paths are walked at every depth.
A failed report write exits 1 with `stack: cannot write the report`.
`Snakefile` decodes `stack load` stderr with `surrogateescape`.
`stack.smk` decodes `stack-unverified` stderr with `surrogateescape`.
A recipe or robot symlink into an unsearchable directory reports `Cannot read required stack input PATH: permission denied`.
A directory below a robot directory that lists but denies search reports the same sentence.
An unreadable sentinel directory reports `[Errno 13] Permission denied` and the Python repr of the path, and `stack load` exits 1.
A `lock_wait` outside i64, or one that is not finite, reports `stack config: lock_wait must be -1 or more (seconds).` and `stack load` exits 1.
