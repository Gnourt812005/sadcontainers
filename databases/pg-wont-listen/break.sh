#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

PGDATA=/var/lib/postgresql/17/main
HBA=/etc/postgresql/17/main/pg_hba.conf
EXPECT=/root/.pg-wont-listen.expected

systemctl start postgresql@17-main

# One role and one database for the app user. The value is random per boot,
# so the check can't be satisfied by a value someone guessed from this file.
nonce=$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')
printf '%s\n' "$nonce" > "$EXPECT"
chmod 600 "$EXPECT"
runuser -u postgres -- psql -v ON_ERROR_STOP=1 -q \
  -c "CREATE ROLE learner LOGIN" \
  -c "CREATE DATABASE shop OWNER learner"
runuser -u postgres -- psql -v ON_ERROR_STOP=1 -q -d shop \
  -c "CREATE TABLE app_settings (key text PRIMARY KEY, value text)" \
  -c "INSERT INTO app_settings VALUES ('catalog_version', '$nonce')" \
  -c "GRANT SELECT ON app_settings TO learner"

# Simulate a crash: SIGKILL the postmaster. Its children notice and exit on their own.
saved=$(cat "$PGDATA/postmaster.pid")
pid=$(head -n1 "$PGDATA/postmaster.pid")
kill -9 "$pid"
# systemd sees the dead main process and runs ExecStop, which deletes the stale
# lock file. Wait for the unit to settle, then leave our own copy behind.
for _ in $(seq 50); do systemctl is-failed --quiet postgresql@17-main && break; sleep 0.2; done

# The leftover lock file is what blocks start-up. Its PID now belongs to a stray
# backend that survived the crash, so the tools see a "running server" and refuse
# to start. (The tools only look at the process name in /proc/PID/cmdline.)
setsid -f bash -c 'exec -a "postgres: checkpointer" sleep infinity' </dev/null >/dev/null 2>&1
sleep 0.5   # setsid -f returns before the child has a PID we can look up
decoy=$(pgrep -n -f '^postgres: checkpointer')
printf '%s\n' "$saved" | sed "1s/.*/$decoy/" > "$PGDATA/postmaster.pid"
chown postgres:postgres "$PGDATA/postmaster.pid"

# Lockdown left over from an earlier audit: local socket clients are rejected.
# TCP lines stay as they were; they are not what the learner is connecting with.
cat > "$HBA" <<'S'
# TYPE  DATABASE        USER            ADDRESS                 METHOD
local   all             postgres                                peer
local   all             all                                     reject
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256
S
chown postgres:postgres "$HBA"
