#!/bin/bash
# Regenerate examples/eon/easyconfigs from the conda-forge recipes with
# eb-stack. Needs git and eb-stack >= 0.11.0; nothing is compiled.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
cache=${EON_PLAN_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/eon-plan}
toolchain=foss/2026.1
easybuild_tag=easybuild-easyconfigs-v5.4.2

# name, repository, commit
pins=(
    "eon-feedstock https://github.com/conda-forge/eon-feedstock 9ed0d474838116b26d5eb123c530e3f5b734ca77"
    "capnproto-feedstock https://github.com/conda-forge/capnproto-feedstock 4f2960ba5a4bd3db6ac651a5057e3c11c22cb3ca"
    # quill 11.1.0: the eOn recipe asks for quill >=11.1.0,<12
    "quill-feedstock https://github.com/conda-forge/quill-feedstock 878fb2870ab694115d83328edd2ce919044f4092"
)

fetch() {
    local dir=$1 url=$2 ref=$3
    if [[ ! -d $dir/.git ]]; then
        git init -q "$dir"
        git -C "$dir" remote add origin "$url"
    fi
    git -C "$dir" fetch -q --depth 1 origin "$ref"
    git -C "$dir" checkout -q FETCH_HEAD
}

mkdir -p "$cache/feedstocks"
for pin in "${pins[@]}"; do
    read -r name url commit <<< "$pin"
    fetch "$cache/feedstocks/$name" "$url" "$commit"
done
fetch "$cache/easybuild-easyconfigs" https://github.com/easybuilders/easybuild-easyconfigs "$easybuild_tag"
easyconfigs=$cache/easybuild-easyconfigs/easybuild/easyconfigs

variant=${1:-core}
bundle=$cache/bundles/eon-$variant
rm -rf "$bundle"
eb-stack package plan \
    --source "$cache/feedstocks/eon-feedstock/recipe/recipe.yaml" --format conda-forge \
    --toolchain "$toolchain" \
    --package-config "$here/packages/common.toml" \
    --package-config "$here/packages/eon-$variant.toml" \
    --easyconfigs "$easyconfigs" \
    --stack-policy "$here/stacks/foss-2026.1.toml" \
    --conda-source "$cache/feedstocks" \
    --out-dir "$bundle"

eb-stack recipe check \
    --recipe "$(ls "$bundle"/easyconfigs/e/eOn/eOn-*.eb)" \
    --easyconfigs "$easyconfigs" --easyconfigs "$bundle/easyconfigs" > "$bundle/recipe-check.json"

mkdir -p "$here/easyconfigs" "$here/plans/$variant"
cp -r "$bundle/easyconfigs/." "$here/easyconfigs/"
cp "$bundle/build-order.json" "$bundle/closure.sbom.cdx.json" "$here/plans/$variant/"
cp "$bundle"/locks/*.lock.json "$here/plans/$variant/"
printf 'bundle: %s\n' "$bundle"
