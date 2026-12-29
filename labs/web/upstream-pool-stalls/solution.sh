#!/usr/bin/env bash
# SPOILER: increase the worker pool and remove the retired upstream from routing.
set -euo pipefail
sed -i 's/^workers = 1$/workers = 8/' /etc/ledger-report/gunicorn.conf.py
sed -i '/server 127\.0\.0\.1:9188;/d' /etc/nginx/sites-available/ledger-report
systemctl restart ledger-report.service nginx.service
