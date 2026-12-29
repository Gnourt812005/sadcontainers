#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Ask the server which file it reads, then remove the stray reject line there.
# Reloading the config is enough: hba changes do not need a restart.
set -euo pipefail
live=$(runuser -u postgres -- psql -tAc 'SHOW hba_file' | tr -d ' ')
sed -i '/ reject$/d' "$live"
runuser -u postgres -- psql -tAc 'SELECT pg_reload_conf()' >/dev/null
sleep 1
