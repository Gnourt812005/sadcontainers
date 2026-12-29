#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
# The live authentication file has a "reject" for loopback above the password
# rule. The server reads it through hba_file, while a tidy copy sits at the
# Debian default path, which is not the one in use.
set -euo pipefail

PW='orders-7Kq2-pw'   # the app's password; check.sh uses the same value

systemctl start postgresql@17-main.service
until runuser -u postgres -- psql -tAc 'select 1' >/dev/null 2>&1; do sleep 0.5; done

runuser -u postgres -- psql -v ON_ERROR_STOP=1 <<SQL
CREATE ROLE appuser LOGIN PASSWORD '$PW';
CREATE DATABASE appdb OWNER appuser;
SQL

# The tidy file at the default location: correct, and not what the server reads.
cat > /etc/postgresql/17/main/pg_hba.conf <<'H'
# TYPE  DATABASE        USER            ADDRESS                 METHOD

local   all             postgres                                peer
local   all             all                                     peer
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256
H

# The live file: same rules, with a reject line above the loopback password rule.
# Postgres matches top to bottom and stops at the first match.
mkdir -p /etc/postgresql/17/main/access
cat > /etc/postgresql/17/main/access/pg_hba.conf <<'H'
# TYPE  DATABASE        USER            ADDRESS                 METHOD

local   all             postgres                                peer
local   all             all                                     peer
host    all             all             127.0.0.1/32            reject
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256
H
chown -R postgres:postgres /etc/postgresql/17/main/access
chmod 0640 /etc/postgresql/17/main/access/pg_hba.conf

# Point the server at the live file. A later line in the config wins.
cat >> /etc/postgresql/17/main/postgresql.conf <<'H'

# Access rules are managed by the platform team in their own directory.
hba_file = '/etc/postgresql/17/main/access/pg_hba.conf'
H

# The app's config, as the learner's home directory would have it.
install -d -o learner -g learner /home/learner/orders
cat > /home/learner/orders/database.env <<H
DATABASE_URL=postgres://appuser:$PW@127.0.0.1:5432/appdb
H
chown learner:learner /home/learner/orders/database.env
chmod 0600 /home/learner/orders/database.env

systemctl restart postgresql@17-main.service
until runuser -u postgres -- psql -tAc 'select 1' >/dev/null 2>&1; do sleep 0.5; done
