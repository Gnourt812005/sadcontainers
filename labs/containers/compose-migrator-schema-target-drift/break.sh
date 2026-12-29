#!/usr/bin/env bash
# SPOILER: the faults ship in compose.yaml (migrator targets the maintenance DB 'postgres',
# api has no ordering on the migrator) and nginx/nginx.conf (port 8081, leaf-only chain).
# This script only issues the certificates: root -> intermediate -> leaf. The leaf is
# installed alone as server.pem; intermediate.pem sits next to it, unused.
set -euo pipefail
podman run --rm --user 0 -v "$PWD/certs:/out" --entrypoint /usr/local/bin/mkcerts.sh "localhost/${LAB_PROJECT}_migrator:latest" /out
