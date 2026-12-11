#!/bin/bash
# Build the source archives for workflow-hello 1.1 and 1.2 from examples/payload.
# The 1.0 archive comes from examples/make-source.sh.
set -euo pipefail
cd "$(dirname "$0")/../.."
for version in 1.1 1.2; do
    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
        --mode='u=rwX,go=rX' \
        --transform="s,^payload,workflow-hello-$version," -C examples -cf - payload |
        gzip -n > "sources/workflow-hello-$version.tar.gz"
    sha256sum "sources/workflow-hello-$version.tar.gz"
done
