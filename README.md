<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/logo/logo-dark.svg">
    <img src="branding/logo/logo-light.svg" alt="easybuild-workflow-template" width="460">
  </picture>
</p>

# easybuild-workflow-template

Content-addressed Snakemake workflow template for reproducible EasyBuild user prefixes on top of [EESSI](https://www.eessi.io) using [eb-local](https://stackhands.github.io/eb-local/).

Documentation: <https://stackhands.github.io/easybuild-workflow-template/>

## Why this template over ad-hoc EasyBuild job scripts

Running `eb-local RECIPE.eb` directly is enough for an exploratory build. When a lab or paper needs reproducible prefixes across clusters, ad-hoc `sbatch` + `eb` scripts silently mutate prefixes in place or pass smoke tests against system binaries.

| Failure mode | Ad-hoc `sbatch` + `eb` script | `easybuild-workflow-template` |
|---|---|---|
| Overwriting a working environment | Rebuilds mutate the same prefix in place | Hashes the recipe, local sources, robot recipes and patches, `target`, `eb_local_version` and the build procedure into `<install_root>/<sha256[:20]>` |
| Wrong compute architecture | Builds quietly for whichever node Slurm picked | `eb-local --cpu-target <target>` builds natively on a node of the target and behind a CPU mask elsewhere; the workflow refuses an `eb-local` whose `--version` is not `eb_local_version` |
| False-positive smoke checks | Command resolves to a system or base EESSI binary | Takes the module's environment from `eb-local dev --json`, resolves the command's real path and fails if it lies outside the owned prefix |
| Repeatability and receipts | Logs overwritten; no verified marker | Keeps `install.log`, `verify.log`, `verified.txt` and the build output (`logs/<recipe>.stdout.log`, plus the EasyBuild logs of a failed build) under `.work/<identity>/` |

## Set up a workspace

Create a repository from this template. Check it out on a filesystem accessible from your compute nodes. Set `install_root` to durable storage approved by your site.

You need an EESSI environment supported by your site and [Pixi](https://pixi.sh/).
The committed Pixi lockfile supplies Python and Snakemake.
Stack mode needs Zig 0.17.1 on `PATH`.
Pixi supplies Python and Snakemake, and Zig 0.17.1 comes from `PATH`.
Snakefile runs `zig build stack` when `zig-out/bin/stack` is absent, and `WORKFLOW_STACK` names another binary.
`pixi run tools` downloads the stackhands tools pinned in `tools.yaml` (`eb-local`, `eb-stack`, `eessi-arch-guard`, `eb-keep-logs`, `eb-staged-rebuild`) into `.tools/bin` (or `WORKFLOW_TOOLS`) and checks each against its SHA-256.
It also fetches the `config.guess` EasyBuild wants for recipes built with `configure` or CMake, and a build copies it below `source_dir`, so the build does not wait a minute per try on a download host that often does not answer.
It needs the network, so run it on a login node; jobs only read the tools.
Every rule puts that directory first on `PATH`.

```bash
pixi install --locked
pixi run tools
cp config.yaml config.local.yaml
```

Edit `config.local.yaml`. It is ignored by Git so your site settings stay in your checkout.

| Setting | How to choose it |
| --- | --- |
| `target` | The EESSI CPU target to build for, such as `x86_64/amd/zen2` (the `EESSI_SOFTWARE_SUBDIR` of the nodes that will run the software). `eb-local` loads EESSI for it; the workflow loads no modules. |
| `eb_local_version` | The `eb-local` version the workflow accepts; `tools.yaml` pins the same version. |
| `install_root` | An owned directory under which the workflow creates distinct installation prefixes. |
| `threads` | The build parallelism, passed to `eb-local --max-parallel`. |

## Plan and run

```bash
pixi run build --dry-run
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=00:10:00 --wrap "pixi run build"
# Also export a relocatable closure archive after smoke verification passes:
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=00:10:00 --wrap "pixi run build all export_closure"
```

`pixi run build` is `snakemake --configfile config.local.yaml --profile profiles/slurm` and runs every rule in the current process, on the cores it may use. Further Snakemake arguments and targets go after the task name. Replace `YOUR_PARTITION` and add any account, memory, or node-local scratch options required by your site. Each run keeps `install.log`, `verify.log`, and `verified.txt` under `.work/<identity>/`. For the bundled example, `verified.txt` contains `Hello from the owned prefix`.

To keep nothing long-lived on a login node and give each build its own job, add a `slurm:` mapping (partition, runtime, constraint) to `config.local.yaml` and submit the one-core coordinator instead; with `profiles/submit`, Snakemake calls `sbatch` for the build and the check:

```bash
sbatch --partition=YOUR_SERVICE_PARTITION --cpus-per-task=1 --time=04:00:00 --wrap "pixi run submit"
```

On a machine without Slurm, set `workstation: true` and run `pixi run build`.

## Use your own recipe

1. Set `recipe` to a checksummed EasyBuild recipe and `sources` to the local source and patch files under `source_dir` (or `[]` when EasyBuild fetches checksummed sources itself).
2. Set `module` to the installed module name, `smoke_command` to the command and arguments, and `expected_output` to its exact standard output.
3. Dry-run again, then submit. `pixi run build --forcerun smoke` re-runs only the smoke check.

A recipe with dependencies EESSI lacks lists their directories under `robot_paths`; every recipe and patch below them is hashed into the prefix identity and handed to EasyBuild's robot. A variant is a second, small config file layered after the site settings: `pixi run submit --configfile config.local.yaml examples/eon/metatomic.yaml`. `examples/eon/` is a complete case: eOn 3.7.1 and its dependencies ported from conda-forge with `eb-stack`, in two variants; `pixi run maintain eon_plan --config variant=core` regenerates its recipes.

`pixi run maintain example_source` regenerates the committed example archive from `examples/payload/`, byte for byte the same whatever the umask, owner or clock. If you change its contents, update the checksum in `recipes/workflow-hello-1.0.eb`.

## Keep a stack of versions and variants

To hold several versions of a package in one owned prefix, add a `stack:` mapping. `stacks/example.yaml` has three versions in two variants; this is the shortest form:

```yaml
# stacks/mystack.yaml, layered after config.local.yaml
stack:
  prefix: /project/mygroup/stack
  robot_paths: [recipes, examples/hello-stack/easyconfigs]
  matrix:
    - name: workflow-hello
      versions: ["1.0", "1.1", "1.2"]
      toolchain: SYSTEM
      sources: ["sources/{name}-{version}.tar.gz"]
      smoke:
        command: [workflow-hello]
        expect: Hello from the owned prefix
```

`pixi run build stack` runs the Snakemake rule `stack`, and that rule needs Zig 0.17.1 on `PATH` or a `WORKFLOW_STACK` binary.

```bash
files="config.local.yaml stacks/mystack.yaml"
pixi run build stack_plan --configfile $files   # what would build, in order
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=04:00:00 \
    --wrap "pixi run build stack --configfile $files"   # build what is missing, sized by eb-stack; check each module
pixi run build stack_status --quiet --configfile $files
pixi run build --cores 32 stack_fill --configfile $files  # the builds of stack alone, without the checks
pixi run build stack --config stack_scheduler=rules --configfile $files  # one job per entry, each on `threads` cores
pixi run build stack_unverified --quiet --configfile $files
pixi run build stack_dependents --quiet --config stack_entry=workflow-hello-1.0 --configfile $files
```

`stack_unverified` lists each installed entry whose smoke check has not run for the current recipe.
The command writes no status file.

`stack_dependents` lists each entry that needs the named `stack_entry`, directly or through other entries.
The listing leaves the named entry out.
The listing follows `needs` only, and a rebuild that comes from a shared robot path stays outside it.
The command writes no status file.
The target comes before `--config` and `--configfile`, which take the words after them.

`stack_status` prints:

```
ID                  MODULE              STATE      SMOKE  CHANGED  NOTE
workflow-hello-1.0  workflow-hello/1.0  installed  ok     no
workflow-hello-1.1  workflow-hello/1.1  installed  ok     no
workflow-hello-1.2  workflow-hello/1.2  installed  ok     no
```

Editing one recipe rebuilds that entry and the entries that `needs` it; entries dropped from the file show as `not in manifest` and stay installed. Installs into the prefix run one at a time. See the stack how-to and reference pages in the documentation.

<!-- stackhands:begin -->
## Part of stackhands

easybuild-workflow-template is one of the [stackhands](https://github.com/stackhands) tools for building, installing and maintaining an HPC software stack with EasyBuild on top of EESSI. See [supersurf.rgoswami.me](https://supersurf.rgoswami.me/) for the full stack walkthrough and comparison with stock EasyBuild, EESSI and Slurm.

| Tool | Job | Docs |
|---|---|---|
| [eb-stack](https://github.com/stackhands/eb-stack) | Turn conda-forge, Spack, PyPI, CRAN and Cargo recipes into easyconfigs; solve, shard and plan an EasyBuild build list | [docs](https://eb-stack.rgoswami.me/) |
| [eb-staged-rebuild](https://github.com/stackhands/eb-staged-rebuild) | Rebuild an installation beside the live one and swap it in, for a stack outside CernVM-FS that jobs read during the rebuild | [docs](https://stackhands.github.io/eb-staged-rebuild/) |
| [eessi-arch-guard](https://github.com/stackhands/eessi-arch-guard) | Reload EESSI and apply hardware-keyed [[env]] rules in a Slurm task that inherited a stack loaded for another CPU or GPU, as srun from a login shell does | [docs](https://stackhands.github.io/eessi-arch-guard/) |
| [eb-local](https://github.com/stackhands/eb-local) | Build on EESSI-extend inside a Slurm job's node-local disk, compile with RPATH, list/uninstall per CPU target, and export/promote/import signed relocatable module closures | [docs](https://stackhands.github.io/eb-local/) |
| [eb-keep-logs](https://github.com/stackhands/eb-keep-logs) | Keep a failed EasyBuild command's own output, which --tmp-logdir does not; rotate a pipeline's log tree | [docs](https://stackhands.github.io/eb-keep-logs/) |
| [eb-pipeline](https://github.com/stackhands/eb-pipeline) | Drive a site's EasyBuild builds and signed closure publication from one site file, through eb-stack, eb-local, eb-staged-rebuild and eb-keep-logs | [docs](https://stackhands.github.io/eb-pipeline/) |
| [rfc9162](https://github.com/stackhands/rfc9162) | Append-only Merkle logs hashed as RFC 9162, with tiled storage and signed checkpoints | [docs](https://stackhands.github.io/rfc9162/) |
| [zig-common](https://github.com/stackhands/zig-common) | The shared Zig library under the Zig tools: system calls, checked files, ELF/relocation/swap primitives, and child processes | [docs](https://stackhands.github.io/zig-common/) |
| **easybuild-workflow-template** | Content-addressed Snakemake workflow template for reproducible EasyBuild user prefixes and closure exports on EESSI | [docs](https://stackhands.github.io/easybuild-workflow-template/) |
<!-- stackhands:end -->
