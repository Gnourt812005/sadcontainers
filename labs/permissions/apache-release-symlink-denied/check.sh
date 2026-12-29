#!/usr/bin/env bash
# SPOILER: verify the deployed assets, unchanged server configuration, and private access.
set -euo pipefail
fail() { echo "$1"; exit 1; }

# Include the list of files so adding a new Apache configuration is detected too.
current=$({ find /etc/apache2 -printf '%y %p %l\n' | sort; find /etc/apache2 -type f -print0 | sort -z | xargs -0 sha256sum; })
[[ $current == "$(cat /root/harbor-apache.sha256)" ]] || fail 'Apache configuration has changed'
sha256sum -c /root/harbor-manifest.sha256 >/dev/null 2>&1 || fail 'release manifest has changed'
[[ -L /srv/harbor/public/current ]] || fail 'the public release link is missing'
[[ $(readlink -f /srv/harbor/public/current) == /srv/harbor/releases/2026-12-21 ]] || fail 'the public release link does not point to the current release'
(cd /srv/harbor/releases/2026-12-21 && sha256sum -c /srv/harbor/manifest.sha256 >/dev/null 2>&1) || fail 'release files do not match the manifest'
[[ -f /srv/harbor/releases/2026-12-21/private/deployment.env ]] || fail 'private deployment file is missing'
if sudo -u www-data test -r /srv/harbor/releases/2026-12-21/private/deployment.env; then
    fail 'the Apache account can read the private deployment file'
fi
systemctl restart apache2 >/dev/null 2>&1 || fail 'Apache failed to restart'
systemctl is-active --quiet apache2 || fail 'Apache is not active'
rm -f /tmp/harbor-check-index /tmp/harbor-check-style
for attempt in {1..18}; do
    if curl --noproxy '*' -fs --max-time 1 http://127.0.0.1:8647/ -o /tmp/harbor-check-index && \
       curl --noproxy '*' -fs --max-time 1 http://127.0.0.1:8647/style.css -o /tmp/harbor-check-style; then
        break
    fi
    sleep 0.5
done
[[ -f /tmp/harbor-check-index && -f /tmp/harbor-check-style ]] || fail 'the site does not answer HTTP'
expected_index=$(awk '$2 == "index.html" {print $1}' /srv/harbor/manifest.sha256)
expected_style=$(awk '$2 == "style.css" {print $1}' /srv/harbor/manifest.sha256)
[[ $(sha256sum /tmp/harbor-check-index | cut -d ' ' -f 1) == "$expected_index" ]] || fail 'landing page does not match the manifest'
[[ $(sha256sum /tmp/harbor-check-style | cut -d ' ' -f 1) == "$expected_style" ]] || fail 'stylesheet does not match the manifest'
status=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' --max-time 2 http://127.0.0.1:8647/private/deployment.env) || fail 'private path check failed'
[[ $status == 403 || $status == 404 ]] || fail 'private deployment file is accessible over HTTP'
