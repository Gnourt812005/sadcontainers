#!/usr/bin/env bash
# SPOILER: send previews through the adapter and enable its demonstration pause.
set -euo pipefail
sed -i 's/127\.0\.0\.1:8539/127.0.0.1:8540/' /etc/nginx/sites-available/preview
sed -i 's/^PREVIEW_DELAY=.*/PREVIEW_DELAY=1.6/' /etc/preview/adapter.env
nginx -t
systemctl restart preview-adapter.service nginx.service
