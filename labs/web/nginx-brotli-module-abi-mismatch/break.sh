#!/usr/bin/env bash
# SPOILER: install a mismatched module after starting nginx, and omit JSON from Brotli types.
set -euo pipefail

mkdir -p /srv/reports /opt/reports/modules
cat > /srv/reports/report.json <<'JSON'
{"service":"reports","status":"ready","description":"The daily reporting service provides operational summaries to internal clients. The daily reporting service provides operational summaries to internal clients. The daily reporting service provides operational summaries to internal clients. The daily reporting service provides operational summaries to internal clients."}
JSON
cat > /etc/nginx/sites-available/reports <<'NGINX'
server {
    listen 8426;
    server_name _;
    root /srv/reports;
    gzip on;
    gzip_types application/json;
    brotli on;
    brotli_types text/plain;
}
NGINX
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/reports /etc/nginx/sites-enabled/reports
systemctl enable nginx.service >/dev/null
systemctl restart nginx.service

# Keep the distribution build available offline, then alter the ABI signature in
# a separate inode so the already-running master retains its loaded module.
module=/usr/lib/nginx/modules/ngx_http_brotli_filter_module.so
cp "$module" /opt/reports/modules/ngx_http_brotli_filter_module.so
cp "$module" "$module.new"
perl -0777 -i -pe 'BEGIN { $n = 0 } $n += s/(\d+,\d+,\d+,)([01])([01]{20,})/$1 . ($2 eq "0" ? "1" : "0") . $3/e; END { die "module signature not found\n" unless $n == 1 }' "$module.new"
mv -f "$module.new" "$module"
# Record the failed reload in the service journal while leaving the old master up.
systemctl reload nginx.service >/dev/null 2>&1 || true
