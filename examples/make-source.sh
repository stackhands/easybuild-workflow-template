#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
    --mode='u=rwX,go=rX' \
    --transform='s,^payload,workflow-hello-1.0,' -C examples -cf - payload |
    gzip -n > sources/workflow-hello-1.0.tar.gz
sha256sum sources/workflow-hello-1.0.tar.gz
