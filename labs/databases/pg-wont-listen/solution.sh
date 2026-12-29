#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

PGDATA=/var/lib/postgresql/17/main
HBA=/etc/postgresql/17/main/pg_hba.conf

# The lock's PID is a stray backend left by the crash. Stop it first, so the data
# directory is no longer in use, then clear the stale lock file.
pid=$(head -n1 "$PGDATA/postmaster.pid")
if grep -q postgres "/proc/$pid/cmdline" 2>/dev/null; then
  kill "$pid"
  while kill -0 "$pid" 2>/dev/null; do sleep 0.2; done
fi
rm -f "$PGDATA/postmaster.pid"

# Put back peer authentication for local socket clients, the Debian default.
sed -i 's/^local\s\+all\s\+all\s\+reject/local   all             all                                     peer/' "$HBA"

systemctl start postgresql@17-main
