#!/bin/bash -l
#SBATCH --job-name=easybuild-workflow
#SBATCH --nodes=1
#SBATCH --ntasks=1

set -euo pipefail
runner=${SNAKEMAKE_BIN:-.pixi/envs/default/bin/snakemake}
settings=${WORKFLOW_CONFIG:-config.local.yaml}
exec "$runner" --cores "${SLURM_CPUS_PER_TASK:-1}" --configfile "$settings" --rerun-incomplete "$@"
