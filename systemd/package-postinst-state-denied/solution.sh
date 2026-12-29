#!/usr/bin/env bash
# SPOILER: restore state access, remove the independent mask, and configure the package.
set -euo pipefail
chown parcelspool:parcelspool /var/lib/parcel-spool
systemctl unmask parcel-spool.service
dpkg --configure parcel-spool
systemctl start parcel-spool.service
