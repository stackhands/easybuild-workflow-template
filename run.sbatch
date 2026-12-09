#!/bin/bash -l
#SBATCH --job-name=easybuild-workflow
#SBATCH --nodes=1
#SBATCH --ntasks=1

set -euo pipefail
runner=${SNAKEMAKE_BIN:-.pixi/envs/default/bin/snakemake}
settings=${WORKFLOW_CONFIG:-config.local.yaml}
latency_wait=${WORKFLOW_LATENCY_WAIT:-60}

if [[ ! -x $runner ]]; then
    printf 'Snakemake runner not found or not executable: %s (run pixi install --locked first)\n' "$runner" >&2
    exit 2
fi
if [[ ! -f $settings ]]; then
    printf 'Workflow config not found: %s (copy config.yaml to config.local.yaml first)\n' "$settings" >&2
    exit 2
fi

exec "$runner" \
    --cores "${SLURM_CPUS_PER_TASK:-1}" \
    --configfile "$settings" \
    --latency-wait "$latency_wait" \
    --rerun-incomplete \
    "$@"
