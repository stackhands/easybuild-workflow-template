#!/bin/bash -l
#SBATCH --job-name=easybuild-coordinator
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1

# One core that stays up for the whole run. Snakemake submits each build and
# check as its own Slurm job (profiles/submit) and waits for it here, so no
# login node carries a long process. Give partition and time on the sbatch
# command line; the time must cover queue wait plus the builds.
set -euo pipefail
runner=${SNAKEMAKE_BIN:-.pixi/envs/default/bin/snakemake}
settings=${WORKFLOW_CONFIG:-config.local.yaml}

if [[ ! -x $runner ]]; then
    printf 'Snakemake runner not found or not executable: %s (run pixi install --locked first)\n' "$runner" >&2
    exit 2
fi
read -r -a setting_files <<< "$settings"
for file in "${setting_files[@]}"; do
    if [[ ! -f $file ]]; then
        printf 'Workflow config not found: %s (copy config.yaml to config.local.yaml first)\n' "$file" >&2
        exit 2
    fi
done

exec "$runner" \
    --profile profiles/submit \
    --configfile "${setting_files[@]}" \
    --rerun-incomplete \
    "$@"
