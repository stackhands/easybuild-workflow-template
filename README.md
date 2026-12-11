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
| Overwriting a working environment | Rebuilds mutate the same prefix in place | Hashes recipe, local sources, `scripts/owned.sh`, `target`, and `eb_local_version` into `<install_root>/<sha256[:20]>` |
| Wrong compute architecture | Builds quietly for whichever node Slurm picked | Exits `2` unless `EESSI_SOFTWARE_SUBDIR == target` and `eb-local --version == eb_local_version` |
| False-positive smoke checks | Command resolves to a system or base EESSI binary | Resolves `realpath -e` and exits `1` if the executable lies outside the owned prefix |
| Repeatability and receipts | Logs overwritten; no verified marker | Keeps `install.log`, `verify.log`, and `verified.txt` under `.work/<identity>/` |

## Set up a workspace

Create a repository from this template. Check it out on a filesystem accessible from your compute nodes. Set `install_root` to durable storage approved by your site.

You need Bash, environment modules, an EESSI environment supported by your site, `eb-local`, and [Pixi](https://pixi.sh/). The committed Pixi lockfile supplies Python and Snakemake for the coordinator.

```bash
pixi install --locked
bash scripts/batteries.sh   # pinned eb-local, eb-stack and the other stackhands tools into .tools/bin
cp config.yaml config.local.yaml
```

Edit `config.local.yaml`. It is ignored by Git so your site settings stay in your checkout.

| Setting | How to choose it |
| --- | --- |
| `modules` | Full module names for the site's EESSI environment and `eb-local`, in load order. An empty list uses the job's existing environment. |
| `target` | The value of `EESSI_SOFTWARE_SUBDIR` on your intended compute node after loading the environment. The workflow compares it with the actual allocation. |
| `eb_local_version` | The version printed by `eb-local --version` in that environment. |
| `install_root` | An owned directory under which the workflow creates distinct installation prefixes. |
| `threads` | The maximum build parallelism. The Slurm allocation may cap this value. |

## Plan and run

```bash
pixi run snakemake --profile profiles/slurm --configfile config.local.yaml --dry-run
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=00:10:00 run.sbatch
# Also export a relocatable closure archive after smoke verification passes:
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=00:10:00 run.sbatch export_closure
```

Replace `YOUR_PARTITION` and add any account, memory, or node-local scratch options required by your site. Each run keeps `install.log`, `verify.log`, and `verified.txt` under `.work/<identity>/`. For the bundled example, `verified.txt` contains `Hello from the owned prefix`.

To keep nothing long-lived on a login node and give each build its own job, add a `slurm:` mapping (partition, runtime, constraint) to `config.local.yaml` and submit the one-core coordinator instead; Snakemake then calls `sbatch` for the build and the check:

```bash
sbatch --partition=YOUR_SERVICE_PARTITION --time=04:00:00 coordinator.sbatch
```

On a machine without Slurm, set `workstation: true` and run `pixi run snakemake --profile profiles/slurm --configfile config.local.yaml`.

Inside an allocation on another scheduler, initialize the site's modules and run `./.pixi/envs/default/bin/snakemake --cores 2 --configfile config.local.yaml --rerun-incomplete`.

## Use your own recipe

1. Set `recipe` to a checksummed EasyBuild recipe and `sources` to the local source and patch files under `source_dir` (or `[]` when EasyBuild fetches checksummed sources itself).
2. Set `module` to the installed module name, `smoke_command` to the command and arguments, and `expected_output` to its exact standard output.
3. Dry-run again, then submit. Append `--forcerun smoke` to re-run only the fresh-shell smoke check.

A recipe with dependencies EESSI lacks lists their directories under `robot_paths`; every recipe and patch below them is hashed into the prefix identity and handed to EasyBuild's robot. A variant is a second, small config file layered after the site settings: `WORKFLOW_CONFIG="config.local.yaml examples/eon/metatomic.yaml"`. `examples/eon/` is a complete case: eOn 3.7.1 and its dependencies ported from conda-forge with `eb-stack`, in two variants.

The committed example archive can be regenerated with `bash examples/make-source.sh` using GNU tar and gzip. If you change its contents, update the checksum in `recipes/workflow-hello-1.0.eb`.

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

```bash
export WORKFLOW_CONFIG="config.local.yaml stacks/mystack.yaml"
pixi run snakemake stack_plan --profile profiles/slurm --configfile $WORKFLOW_CONFIG   # what would build, in order
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=04:00:00 run.sbatch stack   # build what is missing, check each module
pixi run snakemake stack_status --quiet --profile profiles/slurm --configfile $WORKFLOW_CONFIG
```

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
