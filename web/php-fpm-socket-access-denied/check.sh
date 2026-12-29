#!/usr/bin/env bash
# SPOILER: exercise the real PHP handler and its private-directory boundary.
set -euo pipefail
fail() { echo "$1"; exit 1; }

# The private fixture must remain present and readable to the worker at the OS level.
sudo -u www-data test -r /srv/private/notes.txt || fail 'The private fixture is missing or not readable by the worker'
systemctl restart php8.4-fpm apache2 >/dev/null 2>&1 || fail 'Apache or PHP-FPM could not restart'
systemctl is-active --quiet php8.4-fpm && systemctl is-active --quiet apache2 || fail 'Apache or PHP-FPM is not active'

# A fresh PHP file proves that the response came from FPM, and tests a path that
# Unix permissions alone would allow the worker to read.
probe=$(mktemp /srv/inventory/public/probe-XXXXXXXX.php)
trap 'rm -f "$probe"' EXIT
nonce=$(basename "$probe" .php)
cat > "$probe" <<'PHP'
<?php
header('Content-Type: text/plain');
echo PHP_SAPI . "\n";
echo basename(__FILE__, '.php') . "\n";
echo @file_get_contents('/srv/private/notes.txt') === false ? 'private-denied' : 'private-readable';
PHP
chmod 644 "$probe"
url="http://127.0.0.1:8431/$(basename "$probe")"
deadline=$((SECONDS + 8))
while (( SECONDS < deadline )); do
    page=$(curl --noproxy '*' -fsS --max-time 0.5 http://127.0.0.1:8431/ 2>/dev/null || true)
    result=$(curl --noproxy '*' -fsS --max-time 0.5 "$url" 2>/dev/null || true)
    if [[ $page == *'<h1>Parts inventory</h1>'* && $page == *'<p>Copper washers: 120</p>'* && $page == *'<p>Steel brackets: 45</p>'* && $result == $'fpm-fcgi\n'"$nonce"$'\nprivate-denied' ]]; then
        exit 0
    fi
    sleep 0.5
done
fail 'Inventory response or PHP private-directory restriction is incorrect'
