#!/usr/bin/env bash
# SPOILER: align both service configurations with the current release.
set -euo pipefail
sed -i 's@releases/2026.11@releases/2026.12@' /etc/supervisor/conf.d/dashboard.conf
sed -i 's@dashboard-2026.11.sock@dashboard-2026.12.sock@' /etc/nginx/conf.d/dashboard.conf
systemctl restart supervisor
systemctl restart nginx
