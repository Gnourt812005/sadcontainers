#!/usr/bin/env bash
# SPOILER: select the packaged entrypoint and the port it actually listens on.
set -euo pipefail
sed -i 's@/srv/atlas/server.js@/srv/atlas/app.js@; s@backend:7400@backend:7401@' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
