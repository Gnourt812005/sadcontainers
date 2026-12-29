#!/usr/bin/env bash
# SPOILER: persist unconditional worker recovery and the current readiness URL.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
sed -i 's/^autorestart=false$/autorestart=true/' supervisord.conf
sed -i 's@http://127.0.0.1:8080/healthz@http://127.0.0.1:8080/ready@' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d --force-recreate
