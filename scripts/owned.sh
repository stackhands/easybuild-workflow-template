#!/bin/bash
set -eo pipefail

phase=$1 prefix=$2 target=$3 helper=$4 result=$5
shift 5

load_environment() {
    if (( $# )); then
        if ! type module >/dev/null 2>&1; then
            printf '%s\n' 'Initialize environment modules in the batch job first.' >&2
            exit 2
        fi
        module purge
        module load "$@"
    fi
    if [[ ${EESSI_SOFTWARE_SUBDIR:-} != "$target" ]]; then
        printf 'Expected architecture %s; found %s\n' "$target" "${EESSI_SOFTWARE_SUBDIR:-unset}" >&2
        exit 2
    fi
    local version_line name version rest
    version_line=$(eb-local --version)
    read -r name version rest <<< "$version_line"
    if [[ $name != eb-local || $version != "$helper" ]]; then
        printf 'Expected eb-local %s; found %s\n' "$helper" "${version:-unknown}" >&2
        exit 2
    fi
    export EB_LOCAL_PREFIX="$prefix"
}

case $phase in
    install)
        recipe=$1 source_dir=$2 threads=$3
        shift 3
        load_environment "$@"
        eb-local "$recipe" --sourcepath="$source_dir" --max-parallel="$threads"
        printf '%s\n' "$prefix" > "$result"
        ;;
    smoke)
        application=$1 expected=$2
        shift 2
        site_modules=()
        while [[ $1 != -- ]]; do
            site_modules+=("$1")
            shift
        done
        shift
        load_environment "${site_modules[@]}"
        activation=$(eb-local env)
        eval "$activation"
        module load "$application"
        cmd_path=$(type -P "$1" || true)
        if [[ -z $cmd_path ]]; then
            printf 'Executable not found on PATH: %s\n' "$1" >&2
            exit 1
        fi
        executable=$(realpath -e "$cmd_path")
        resolved_prefix=$(realpath -m "$prefix")
        case $executable in
            "$resolved_prefix"/*) ;;
            *) printf 'Executable is outside the owned prefix: %s\n' "$executable" >&2; exit 1 ;;
        esac
        shift
        output=$("$executable" "$@")
        if [[ $output != "$expected" ]]; then
            printf 'Unexpected smoke-test output:\n%s\n' "$output" >&2
            exit 1
        fi
        printf '%s\n' "$output" > "$result"
        ;;
    *)
        printf 'Unknown phase: %s\n' "$phase" >&2
        exit 2
        ;;
esac
