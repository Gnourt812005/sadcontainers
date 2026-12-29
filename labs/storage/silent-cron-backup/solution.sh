#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# The job runs as backupsvc, so backupsvc must own the destination. Owning it
# (rather than opening it to everyone) keeps the permissions tight.
set -euo pipefail

chown backupsvc:backupsvc /srv/backups/nightly
chmod 0750 /srv/backups/nightly
