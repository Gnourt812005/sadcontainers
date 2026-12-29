#!/usr/bin/env bash
# SPOILER: drop the db alias and bind MariaDB to loopback; the SELECT-only grant comes from the seed.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# Let the first boot finish seeding before the db is recreated.
for _ in $(seq 120); do
  podman exec "${LAB_PROJECT}_db_1" mariadb -e 'SELECT 1 FROM inventory.items LIMIT 1' >/dev/null 2>&1 && break
  sleep 0.5
done

# Keep the faults in the working copy so stack recreation preserves them.
sed -i -e 's/^        aliases: \[inventory-db\]$/        aliases: [db]/' compose.yaml
sed -i -e 's/^bind-address = .*/bind-address = 127.0.0.1/' db/mariadb.conf.d/50-server.cnf
podman-compose -p "$LAB_PROJECT" up -d api db >/dev/null 2>&1
