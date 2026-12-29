#!/usr/bin/env bash
# SPOILER: restore the alias, listen on all interfaces, grant INSERT on adjustments.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

sed -i -e 's/^        aliases: \[db\]$/        aliases: [db, inventory-db]/' compose.yaml
sed -i -e 's/^bind-address = .*/bind-address = 0.0.0.0/' db/mariadb.conf.d/50-server.cnf
podman-compose -p "$LAB_PROJECT" up -d api db >/dev/null 2>&1
db="${LAB_PROJECT}_db_1"
for _ in $(seq 40); do podman exec "$db" mariadb -e 'SELECT 1 FROM inventory.items LIMIT 1' >/dev/null 2>&1 && break; sleep 0.5; done
# Privileges live in the data volume, so this survives recreation.
podman exec "$db" mariadb -e "GRANT INSERT ON inventory.adjustments TO 'inventory_app'@'%'"
