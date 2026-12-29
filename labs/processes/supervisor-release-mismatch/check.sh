#!/usr/bin/env bash
# SPOILER: verify the release files, supervised process and HTTPS service after restarts.
set -uo pipefail
fail() { echo "$1"; exit 1; }

sha256sum -c --status <<'SUMS' || fail 'release files have changed or are missing'
689a8bab32935a0e17df8c566d6bce287d8e2593529647c22b2c6b380826ed50  /opt/dashboard/releases/2026.11/app.py
689a8bab32935a0e17df8c566d6bce287d8e2593529647c22b2c6b380826ed50  /opt/dashboard/releases/2026.12/app.py
5b760af01d3e85c9c2f0adeaa654615938f63e2a7d920e57ad7e575000f6331c  /opt/dashboard/releases/2026.11/release.conf
ad54b4facaaf2247b161c47999aaf679c33901ded4ed0104f5bd116e122a308f  /opt/dashboard/releases/2026.12/release.conf
SUMS
systemctl restart supervisor nginx >/dev/null 2>&1 || fail 'a service failed to restart'
for _ in {1..15}; do
    pid=$(supervisorctl pid dashboard 2>/dev/null || true)
    if [[ $pid =~ ^[1-9][0-9]*$ ]] && \
       [[ $(readlink -f "/proc/$pid/cwd" 2>/dev/null) == /opt/dashboard/releases/2026.12 ]] && \
       [[ $(curl -fsS --max-time 0.2 --noproxy '*' --unix-socket /run/dashboard/dashboard-2026.12.sock http://localhost/ 2>/dev/null) == dashboard-2026.12 ]] && \
       [[ $(curl -kfsS --max-time 0.2 --noproxy '*' https://127.0.0.1:9447/ 2>/dev/null) == dashboard-2026.12 ]]; then
        exit 0
    fi
    sleep 0.2
done
fail 'the current dashboard is not available through HTTPS'
