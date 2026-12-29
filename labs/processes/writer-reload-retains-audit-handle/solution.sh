#!/usr/bin/env bash
# SPOILER: change both effective paths, then reload without replacing the process.
set -euo pipefail
sed -i 's|^primary = .*|primary = /var/log/parcel-writer/jobs.log|' /etc/parcel-writer/writer.conf
sed -i 's|^audit = .*|audit = /var/log/parcel-writer/audit.log|' /etc/parcel-writer/conf.d/site.conf
systemctl reload parcel-writer.service
