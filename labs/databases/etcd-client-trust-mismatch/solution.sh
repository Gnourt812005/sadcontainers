#!/usr/bin/env bash
# SPOILER: point the reader at the active CA and a certificate valid for clients.
set -euo pipefail
sed -i 's@retired-ca.crt@ca.crt@; s@reader-old.crt@reader.crt@; s@reader-old.key@reader.key@' /etc/config-reader/environment
# Avoid two reader starts: Requires= propagates an etcd restart to an active reader.
systemctl stop config-reader.service
systemctl restart config-etcd.service
systemctl start config-reader.service
