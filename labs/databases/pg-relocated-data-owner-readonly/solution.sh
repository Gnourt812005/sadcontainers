#!/usr/bin/env bash
# SPOILER: restore the database owner's access and writable transactions.
set -euo pipefail
chown -R postgres:postgres /srv/measurements/data
sed -i 's/^[[:space:]]*default_transaction_read_only[[:space:]]*=.*/default_transaction_read_only = off/' /etc/postgresql/17/main/conf.d/maintenance.conf
systemctl reset-failed postgresql@17-main.service
systemctl start postgresql@17-main.service
