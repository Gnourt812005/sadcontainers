#!/usr/bin/env bash
# First boot: create the data directory and load the seed. Later boots reuse the volume.
set -euo pipefail
mkdir -p /run/mysqld /var/lib/mysql
chown mysql:mysql /run/mysqld /var/lib/mysql
# The marker keeps a first boot that was interrupted from being mistaken for finished data.
if [[ ! -f /var/lib/mysql/.seeded ]]; then
  find /var/lib/mysql -mindepth 1 -delete
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql --auth-root-authentication-method=socket >/dev/null
  mariadbd --user=mysql --skip-networking &
  pid=$!
  for _ in $(seq 60); do mariadb-admin ping --silent 2>/dev/null && break; sleep 0.5; done
  mariadb < /opt/seed.sql
  mariadb-admin shutdown
  wait "$pid" || true
  touch /var/lib/mysql/.seeded
fi
exec mariadbd --user=mysql
