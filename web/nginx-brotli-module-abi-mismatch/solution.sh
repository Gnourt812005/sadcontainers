#!/usr/bin/env bash
# SPOILER: restore the matching distribution module and enable Brotli for JSON.
set -euo pipefail
install -m 644 /opt/reports/modules/ngx_http_brotli_filter_module.so /usr/lib/nginx/modules/ngx_http_brotli_filter_module.so
sed -i 's/brotli_types text\/plain;/brotli_types text\/plain application\/json;/' /etc/nginx/sites-available/reports
nginx -t
systemctl restart nginx.service
