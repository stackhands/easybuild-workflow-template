# EasyBuild workflow template

Use this template to build an EasyBuild recipe with [eb-local](https://stackhands.github.io/eb-local/), install it in an owned prefix, and test the installed module in a fresh shell. Snakemake records the recipe, local source inputs, and configuration that select each installation.

## Set up a workspace

Create a repository from this template. Check it out on a filesystem accessible from your compute nodes. Set the install root to durable storage approved by your site. The example uses a directory under your home directory. If your site requires project storage for software, use an owned project path instead.

You need Bash, environment modules, an EESSI environment supported by your site, eb-local, and [Pixi](https://pixi.sh/). The committed Pixi lockfile supplies Python and Snakemake for the coordinator.

```bash
pixi install --locked
cp config.yaml config.local.yaml
```

Edit `config.local.yaml`. It is ignored by Git so your site settings stay in your checkout.

| Setting | How to choose it |
| --- | --- |
| `modules` | Full module names for the site's EESSI environment and eb-local, in load order. An empty list uses the job's existing environment. |
| `target` | The value of `EESSI_SOFTWARE_SUBDIR` on your intended compute node after loading the environment. The workflow compares it with the actual allocation. |
| `eb_local_version` | The version printed by `eb-local --version` in that environment. |
| `install_root` | An owned directory under which the workflow creates distinct installation prefixes. |
| `threads` | The maximum build parallelism. The Slurm allocation may cap this value. |

Keep the example recipe and test settings for the first run.

## Plan and run

Preview the two steps from the checkout.

```bash
pixi run snakemake --cores 2 --configfile config.local.yaml --dry-run
```

On a Slurm site, submit one job with your partition and build-storage options. The workflow runs inside the allocation with Snakemake's local executor.

```bash
sbatch --partition=YOUR_PARTITION --cpus-per-task=2 --time=00:10:00 run.sbatch
```

Replace `YOUR_PARTITION` and add any account, memory, or node-local scratch options required by your site. The stdout file named by Slurm shows which rules ran. Each run also keeps `install.log`, `verify.log`, and the resulting `verified.txt` under `.work/<input-id>/`. For the example, the receipt contains `Hello from the owned prefix`.

Inside an allocation on another scheduler, initialize the site's modules and run `./.pixi/envs/default/bin/snakemake --cores 2 --configfile config.local.yaml --rerun-incomplete` from the checkout.

## Use your own recipe

1. Set `recipe` to a checksummed EasyBuild recipe and set `sources` to the local source and patch files it uses. Keep those files under `source_dir`. A recipe that fetches its own checksummed sources can use an empty `sources` list.
2. Set `module` to the full installed module name. Give `smoke_command` as a list containing the executable name and any arguments. Set `expected_output` to the command's standard output. The test checks that the executable resolves inside the owned installation prefix.
3. Dry-run again, then submit. Changes to the recipe, declared local inputs, or workflow settings select a new prefix. Reusing the same inputs reuses the completed receipts. To run the load and smoke check again, append `--forcerun smoke` to the Snakemake arguments.

The committed example archive can be regenerated with `bash examples/make-source.sh` using GNU tar and gzip. If you change its contents, update the checksum in the example recipe.
