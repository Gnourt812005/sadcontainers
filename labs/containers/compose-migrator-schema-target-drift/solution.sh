#!/usr/bin/env bash
# SPOILER: point the migrator at 'booking', order the api after it, fix the proxy port, serve the full chain.
set -euo pipefail
sed -i 's/MIGRATE_DB: postgres/MIGRATE_DB: booking/' compose.yaml
sed -i "/api.py/a\    depends_on:\n      migrator:\n        condition: service_completed_successfully" compose.yaml
sed -i 's/api:8081/api:8080/' nginx/nginx.conf
cat certs/server.pem certs/intermediate.pem > certs/fullchain.pem
sed -i 's#certs/server.pem;#certs/fullchain.pem;#' nginx/nginx.conf
podman-compose -p "$LAB_PROJECT" up -d --force-recreate migrator api nginx >/dev/null 2>&1
