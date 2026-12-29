#!/usr/bin/env bash
# SPOILER: restore the packaged client and point the resolver at the authority.
set -euo pipefail
dpkg -i /opt/packages/bind9-dnsutils_*.deb
sed -i 's/127\.0\.0\.1#1055/127.0.0.1#1054/' /etc/harbor-dns/resolver.conf
systemctl restart harbor-authority.service harbor-resolver.service
systemctl reset-failed harbor-dashboard.service
systemctl restart harbor-dashboard.service
