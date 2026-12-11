#!/bin/bash
set -euo pipefail

if (( $# < 5 )); then
    printf 'Usage: %s <install|smoke|export|ledger|publish> <prefix> <target> <eb-local-version> <result> [args...]\n' "$0" >&2
    exit 2
fi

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
    # Pinned tools from scripts/batteries.sh win over the login environment.
    local tools=${WORKFLOW_TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.tools/bin}
    if [[ -d $tools ]]; then
        PATH=$tools:$PATH
    fi
    # A job submitted from a login node inherits the stack loaded for the
    # login node's CPU. eessi-arch-guard reloads it for the node the job
    # landed on; its output is only evaluated when it succeeded.
    if [[ ${EESSI_SOFTWARE_SUBDIR:-} != "$target" ]] && command -v eessi-arch-guard >/dev/null 2>&1; then
        local reload
        if ! reload=$(eessi-arch-guard --shell --strict); then
            printf 'eessi-arch-guard could not reload EESSI for this node.\n' >&2
            exit 2
        fi
        eval "$reload"
    fi
    if [[ ${EESSI_SOFTWARE_SUBDIR:-} != "$target" ]]; then
        printf 'Expected architecture %s; found %s\n' "$target" "${EESSI_SOFTWARE_SUBDIR:-unset}" >&2
        exit 2
    fi
    if ! command -v eb-local >/dev/null 2>&1; then
        printf 'eb-local not found on PATH.\n' >&2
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
        if (( $# < 4 )); then
            printf 'install phase requires <recipe> <source_dir> <threads> <robot_paths> [modules...] [-- eb options...]\n' >&2
            exit 2
        fi
        recipe=$1 source_dir=$2 threads=$3 robot=$4
        shift 4
        site_modules=()
        while (( $# )); do
            if [[ $1 == -- ]]; then
                shift
                break
            fi
            site_modules+=("$1")
            shift
        done
        load_environment "${site_modules[@]}"
        mkdir -p "$(dirname "$result")"
        build_args=("$recipe" --sourcepath="$source_dir" --max-parallel="$threads")
        if [[ -n $robot ]]; then
            # EasyBuild searches these directories before its own recipes and
            # builds whatever the recipe needs that the base stack lacks.
            build_args+=(--robot="$robot")
        fi
        leading=()
        rest=()
        has_rebuild=0
        for option in "$@"; do
            if [[ $option == --workstation ]]; then
                leading+=("$option")
            else
                if [[ $option == --rebuild || $option == --force || $option == -f ]]; then
                    has_rebuild=1
                fi
                rest+=("$option")
            fi
        done
        # In stack mode, entries share one prefix and track state with
        # .stack/installed/<eid>.<ehash>. When a recipe changes, an older
        # sentinel for the same <eid> exists; pass --rebuild so EasyBuild
        # rebuilds the edited entry instead of skipping the existing module.
        stack_dir=$(dirname "$result")
        stack_base=$(basename "$result")
        stack_eid=""
        if [[ $(basename "$stack_dir") == installed && $(basename "$(dirname "$stack_dir")") == .stack && $stack_base == *.* ]]; then
            stack_eid=${stack_base%.*}
            if (( ! has_rebuild )); then
                shopt -s nullglob
                old_sentinels=("$stack_dir/$stack_eid".*)
                shopt -u nullglob
                for old in "${old_sentinels[@]}"; do
                    if [[ $old != "$result" ]]; then
                        rest+=(--rebuild)
                        break
                    fi
                done
            fi
        fi
        # Keep the build's own output beside the workflow state. When the
        # build fails, eb-keep-logs copies the EasyBuild session log and the
        # failing command's output next to it before the node-local
        # workspace is cleaned up.
        name=$(basename "$recipe" .eb)
        logdir=${WORKFLOW_LOGDIR:-}
        status=0
        if [[ -n $logdir ]]; then
            mkdir -p "$logdir"
            eb-local "${leading[@]}" "${build_args[@]}" "${rest[@]}" 2>&1 | tee "$logdir/$name.stdout.log" || status=${PIPESTATUS[0]}
        else
            eb-local "${leading[@]}" "${build_args[@]}" "${rest[@]}" || status=$?
        fi
        if (( status )); then
            if [[ -n $logdir ]] && command -v eb-keep-logs >/dev/null 2>&1; then
                # eb-local points EasyBuild's session logs at <prefix>/.eb-local/logs.
                eb-keep-logs failed "$status" "$name" "$logdir" "$prefix/.eb-local/logs" || true
            fi
            exit "$status"
        fi
        printf '%s\n' "$prefix" > "$result"
        if [[ -n $stack_eid ]]; then
            shopt -s nullglob
            for old in "$stack_dir/$stack_eid".*; do
                [[ $old == "$result" ]] || rm -f "$old"
            done
            shopt -u nullglob
        fi
        ;;
    smoke)
        if (( $# < 3 )); then
            printf 'smoke phase requires <module> <expected> [site_modules...] -- <command...>\n' >&2
            exit 2
        fi
        application=$1 expected=$2
        shift 2
        site_modules=()
        found_sep=0
        while (( $# )); do
            if [[ $1 == -- ]]; then
                found_sep=1
                shift
                break
            fi
            site_modules+=("$1")
            shift
        done
        if (( ! found_sep || $# == 0 )); then
            printf 'smoke phase requires -- followed by the command to run.\n' >&2
            exit 2
        fi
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
        # WORKFLOW_SMOKE_MODE=regex reads <expected> as a POSIX extended
        # regular expression matched anywhere in the output; the default is
        # an exact comparison.
        if [[ ${WORKFLOW_SMOKE_MODE:-exact} == regex ]]; then
            if [[ ! $output =~ $expected ]]; then
                printf 'Smoke-test output does not match %s:\n%s\n' "$expected" "$output" >&2
                exit 1
            fi
        elif [[ $output != "$expected" ]]; then
            printf 'Unexpected smoke-test output:\n%s\n' "$output" >&2
            exit 1
        fi
        mkdir -p "$(dirname "$result")"
        printf '%s\n' "$output" > "$result"
        verify_dir=$(dirname "$result")
        verify_base=$(basename "$result")
        if [[ $(basename "$verify_dir") == verified && $(basename "$(dirname "$verify_dir")") == .stack && $verify_base == *.* ]]; then
            verify_eid=${verify_base%.*}
            shopt -s nullglob
            for old in "$verify_dir/$verify_eid".*; do
                [[ $old == "$result" ]] || rm -f "$old"
            done
            shopt -u nullglob
        fi
        ;;
    export)
        if (( $# < 2 )); then
            printf 'export phase requires <module> <--no-sign|--sign=KEY> [site_modules...]\n' >&2
            exit 2
        fi
        application=$1 sign_arg=$2
        shift 2
        sign_key=""
        case $sign_arg in
            --no-sign) ;;
            --sign=*) sign_key=${sign_arg#--sign=} ;;
            *)
                printf 'Invalid sign argument for export phase: %s\n' "$sign_arg" >&2
                exit 2
                ;;
        esac
        load_environment "$@"
        mkdir -p "$(dirname "$result")"
        export_args=(closure export "$application" -o "$result")
        if [[ -n $sign_key ]]; then
            export_args+=(--sign "$sign_key")
        fi
        # The JSON line names the closure id and archive digest the ledger records.
        eb-local "${export_args[@]}" --json > "$result.json"
        if [[ ! -s $result ]]; then
            printf 'Closure archive was not created: %s\n' "$result" >&2
            exit 1
        fi
        ;;
    ledger)
        if (( $# < 6 )); then
            printf 'ledger phase requires <module> <archive> <log> <key> <public-key> <actor> [site_modules...]\n' >&2
            exit 2
        fi
        application=$1 archive=$2 log=$3 key=$4 public_key=$5 actor=$6
        shift 6
        load_environment "$@"
        if ! command -v eb-stack >/dev/null 2>&1; then
            printf 'eb-stack not found on PATH (run scripts/batteries.sh).\n' >&2
            exit 2
        fi
        if ! command -v python3 >/dev/null 2>&1; then
            printf 'python3 not found on PATH (required for ledger JSON serialization).\n' >&2
            exit 2
        fi
        mkdir -p "$(dirname "$log")" "$(dirname "$result")"
        record=$(mktemp)
        trap 'rm -f "$record"' EXIT
        python3 - "$archive.json" "$record" "$actor" "$(basename "$archive")" \
            "$application" "$prefix" "${EESSI_VERSION:-eessi}" "$target" <<'PY'
import json
import sys

meta_path, out_path, actor, archive_name, app, prefix, stack, target = sys.argv[1:9]
with open(meta_path, encoding="utf-8") as fh:
    meta = json.load(fh)
closure_id = meta.get("closure_id") or ""
digest = meta.get("archive_sha256") or ""
fmt = meta.get("format") or ""
if not closure_id or not digest:
    sys.stderr.write(f"Cannot read closure id and digest from {meta_path}\n")
    sys.exit(1)
record = {
    "action": "closure",
    "actor": actor,
    "build": {"event_id": f"closure:{closure_id}:{digest}"},
    "closure": {
        "archive": archive_name,
        "archive_sha256": digest,
        "closure_id": closure_id,
        "format": fmt,
        "modules": [app],
    },
    "location": prefix,
    "module": app,
    "stack": stack,
    "target": target,
}
with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(record, fh, sort_keys=True, separators=(",", ":"))
    fh.write("\n")
PY
        head=$log.head.json
        appended=$(eb-stack ledger append "$record" --log "$log" --key "$key" --head-out "$head")
        printf '%s\n' "$appended"
        index=$(sed -n 's/^\(appended\|already recorded\) record \([0-9][0-9]*\).*/\2/p' <<< "$appended" | head -n 1)
        if [[ -z $index ]]; then
            printf 'Cannot read the record index from eb-stack ledger append.\n' >&2
            exit 1
        fi
        eb-stack ledger prove --log "$log" --record "$index" --head "$head" --public-key "$public_key" --out "$result"
        # The receiver's check: the archive is the one the signed log recorded.
        eb-local closure verify "$archive" --ledger-proof "$result" --ledger-pubkey "$public_key"
        ;;
    publish)
        if (( $# < 6 )); then
            printf 'publish phase requires <module> <recipe> <project> <robot_paths> <threads> <ledger-config> [site_modules...] [-- eb options...]\n' >&2
            exit 2
        fi
        application=$1 recipe=$2 project=$3 robot=$4 threads=$5 ledger_config=$6
        shift 6
        site_modules=()
        while (( $# )); do
            if [[ $1 == -- ]]; then
                shift
                break
            fi
            site_modules+=("$1")
            shift
        done
        load_environment "${site_modules[@]}"
        mkdir -p "$project" "$(dirname "$result")"
        extend="EESSI-extend/${EESSI_VERSION:?EESSI_VERSION is not set; load EESSI first}-easybuild"
        # The shared tree EESSI-extend installs into for this project and CPU.
        tree=$(
            unset EESSI_USER_INSTALL
            # shellcheck disable=SC2030  # this subshell only reads the path
            export EESSI_PROJECT_INSTALL=$project
            module load "$extend" >/dev/null 2>&1
            printf '%s' "${EASYBUILD_INSTALLPATH:-}"
        )
        if [[ -z $tree ]]; then
            printf 'EESSI-extend did not set EASYBUILD_INSTALLPATH for %s\n' "$project" >&2
            exit 2
        fi
        if [[ ! -e $tree/modules/all/$application.lua ]]; then
            # First publication: copy the verified build from the owned
            # prefix (EB_LOCAL_PREFIX), relocated, with no second build.
            eb-local closure promote "$application" --to "$project"
            route=promote
        else
            unset EESSI_USER_INSTALL
            # shellcheck disable=SC2031  # set again here for this shell
            export EESSI_PROJECT_INSTALL=$project
            module load "$extend"
            # Replacement: rebuild beside the live tree, check the stage,
            # and exchange the directories in one call. Running jobs keep
            # the files they have open; new jobs load the new build.
            if ! command -v eb-staged-rebuild >/dev/null 2>&1; then
                printf 'eb-staged-rebuild not found on PATH (run scripts/batteries.sh).\n' >&2
                exit 2
            fi
            rebuild_args=(run --software "$tree/software" --modules "$tree/modules" --verify
                          --build-dir "${TMPDIR:-$tree/.build}")
            if [[ -n $ledger_config ]]; then
                rebuild_args+=(--ledger-config "$ledger_config")
            fi
            build_opts=(--parallel="$threads")
            if [[ -n $robot ]]; then
                build_opts+=(--robot="$robot")
            fi
            # Keep the rebuild's own output beside the workflow state. EasyBuild
            # writes each command's output under its temporary directory, which
            # is otherwise on the node and gone when the job ends.
            logdir=${WORKFLOW_LOGDIR:-}
            if [[ -n $logdir ]]; then
                mkdir -p "$logdir/publish-eb-tmp"
                export EASYBUILD_TMPDIR=$logdir/publish-eb-tmp
                status=0
                eb-staged-rebuild "${rebuild_args[@]}" -- "$recipe" "${build_opts[@]}" "$@" 2>&1 \
                    | tee "$logdir/$(basename "$recipe" .eb).publish.log" || status=${PIPESTATUS[0]}
                if (( status )); then
                    printf 'publish rebuild failed; EasyBuild logs and command output are under %s\n' "$logdir/publish-eb-tmp" >&2
                    exit "$status"
                fi
            else
                eb-staged-rebuild "${rebuild_args[@]}" -- "$recipe" "${build_opts[@]}" "$@"
            fi
            route=staged-rebuild
        fi
        printf '%s %s %s\n' "$route" "$application" "$tree" > "$result"
        ;;
    *)
        printf 'Unknown phase: %s\n' "$phase" >&2
        exit 2
        ;;
esac
