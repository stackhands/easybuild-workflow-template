#!/bin/bash
# Install the pinned stackhands tools into .tools/bin. scripts/owned.sh puts
# that directory first on PATH, so a run uses these versions whatever the
# login environment carries. Every download is checked against its SHA-256.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
dest=${WORKFLOW_TOOLS:-$root/.tools/bin}
base=https://github.com/stackhands

case $(uname -m) in
    x86_64) arch=x86_64 ;;
    aarch64) arch=aarch64 ;;
    *) printf 'Unsupported machine: %s\n' "$(uname -m)" >&2; exit 2 ;;
esac

# tool, architecture, release asset, SHA-256
pins=(
    "eb-local x86_64 eb-local/releases/download/v3.8.0/eb-local-3.8.0-x86_64-linux-musl 2faa6fc52d1b60b063d5c229cd2aa5244d3d7793b620ea0c67fe225066185cec"
    "eb-local aarch64 eb-local/releases/download/v3.8.0/eb-local-3.8.0-aarch64-linux-musl 8ce8422ce59fed14d174a7370ea43adf2d8992882633a88129d3774b0cb1d923"
    "eessi-arch-guard x86_64 eessi-arch-guard/releases/download/v0.5.0/eessi-arch-guard-0.5.0-x86_64-linux-musl b71a92e7bebbd2c80067c4651dc98187b8286165c2f461652d8a1e9be9ecbfe9"
    "eessi-arch-guard aarch64 eessi-arch-guard/releases/download/v0.5.0/eessi-arch-guard-0.5.0-aarch64-linux-musl b0d79cec4c609674ecfe25690832dc3d9422a1dddf652e99c1f5eabb09befd59"
    "eb-keep-logs x86_64 eb-keep-logs/releases/download/v0.4.1/eb-keep-logs-0.4.1-x86_64-linux-musl 6bf8f5687659bbb76a4b45e3d837f16a81d1e2befe42925f34ce8bf3f29118e3"
    "eb-keep-logs aarch64 eb-keep-logs/releases/download/v0.4.1/eb-keep-logs-0.4.1-aarch64-linux-musl 18b36a286cc8fb7813d794ea95bdc7ac982b9358fcf6618aa76b0c720ee9a75a"
    "eb-staged-rebuild x86_64 eb-staged-rebuild/releases/download/v3.1.1/eb-staged-rebuild-3.1.1-x86_64-linux-musl 91b7f3a0c863ad689004150f19cc8cf6f1bdbe3b58f50b2e3f9ea78fc0d0cf3d"
    "eb-staged-rebuild aarch64 eb-staged-rebuild/releases/download/v3.1.1/eb-staged-rebuild-3.1.1-aarch64-linux-musl 3f947321ab8eee97a7ec9b0032225fef153da750bd6f3648c52fa5c6a92f535d"
    "eb-stack x86_64 eb-stack/releases/download/v0.11.0/eb_stack-x86_64-unknown-linux-musl.tar.xz 41a56e42851e10970293c9b5501d0b20571916f58d5c48fea17c7a62a4d3cf05"
    "eb-stack aarch64 eb-stack/releases/download/v0.11.0/eb_stack-aarch64-unknown-linux-musl.tar.xz 92a7b2803d8074d1b4208ef3b0097559c3588da2046f45da9ab47e86562192e1"
    "eb-pipeline x86_64 eb-pipeline/releases/download/v0.7.1/eb-pipeline-x86_64-unknown-linux-musl.tar.xz 06839c1f3c93a84ef1ecd6750c4d4d376f8a57dd295e3ce7b510913a39155971"
    "eb-pipeline aarch64 eb-pipeline/releases/download/v0.7.1/eb-pipeline-aarch64-unknown-linux-musl.tar.xz 3983178e62265dadcd08378e5c68bfa0dece5caddc73f9548150ac8e2786e079"
)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$dest"
for pin in "${pins[@]}"; do
    read -r tool pin_arch asset sum <<< "$pin"
    [[ $pin_arch == "$arch" ]] || continue
    file=$tmp/${asset##*/}
    curl -sSfL -o "$file" "$base/$asset"
    printf '%s  %s\n' "$sum" "$file" | sha256sum --check --quiet -
    case $file in
        *.tar.xz)
            mkdir -p "$tmp/$tool"
            tar -xJf "$file" -C "$tmp/$tool"
            # Release archives hold one directory with the executables.
            for exe in "$tmp/$tool"/*/*; do
                if [[ -f $exe && -x $exe ]]; then
                    install -m 755 "$exe" "$dest/${exe##*/}"
                fi
            done
            ;;
        *) install -m 755 "$file" "$dest/$tool" ;;
    esac
    printf 'installed %s\n' "$tool"
done
printf 'tools: %s\n' "$dest"
