#!/usr/bin/env bash
# SPOILER: apply the missing MariaDB schema and relocate PostgreSQL's table.
set -euo pipefail
# SQL comes from a container file; forwarding stdin would consume this script's
# remaining commands because the runner executes it with bash -s.
podman exec "${LAB_PROJECT}_maria_1" bash -c 'mariadb inventory < /srv/inventory/migrations/002_reservations.sql'
podman exec "${LAB_PROJECT}_postgres_1" runuser -u postgres -- psql -v ON_ERROR_STOP=1 -d inventory -c 'ALTER TABLE maintenance.reservations SET SCHEMA public'
