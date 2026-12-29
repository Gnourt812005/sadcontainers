#!/usr/bin/env bash
# SPOILER: check the real package, its installed unit, and processing across a restart.
set -euo pipefail
fail() { echo "$1"; exit 1; }
[[ $(dpkg-query -W -f='${Status}' parcel-spool 2>/dev/null) == 'install ok installed' ]] || fail 'parcel-spool is not fully configured'
[[ $(dpkg-query -W -f='${Version}' parcel-spool 2>/dev/null) == '1.0-1' ]] || fail 'unexpected package version'
[[ -z $(dpkg --audit parcel-spool) ]] || fail 'parcel-spool has package database problems'
systemctl is-enabled --quiet parcel-spool.service || fail 'parcel-spool is not enabled'
# Compare against the supplied package to reject substitute units or processors.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -x /opt/parcel-packages/parcel-spool_1.0-1_all.deb "$tmp" || fail 'offline package is unavailable'
cmp -s "$tmp/lib/systemd/system/parcel-spool.service" /lib/systemd/system/parcel-spool.service || fail 'packaged service unit was changed'
cmp -s "$tmp/usr/local/libexec/parcel-spool" /usr/local/libexec/parcel-spool || fail 'packaged processor was changed'
[[ ! -e /etc/systemd/system/parcel-spool.service ]] || fail 'a service unit override replaces the packaged unit'
[[ ! -d /etc/systemd/system/parcel-spool.service.d ]] || fail 'service overrides are present'
[[ $(stat -c '%U:%G' /var/lib/parcel-spool) == 'parcelspool:parcelspool' ]] || fail 'state directory ownership is incorrect'

probe() {
    local name="check-$(cat /proc/sys/kernel/random/uuid)" text="parcel $1 $(cat /proc/sys/kernel/random/uuid)" expected before i
    expected=$(printf '%s\n' "$text" | tr '[:lower:]' '[:upper:]')
    before=$(cat /var/lib/parcel-spool/count)
    printf '%s\n' "$text" > "/var/spool/parcel-spool/in/$name.job"
    for ((i=0; i<16; i++)); do
        if [[ -f /var/spool/parcel-spool/out/$name.result ]]; then
            [[ $(cat "/var/spool/parcel-spool/out/$name.result") == "$expected" ]] || fail 'spool result is incorrect'
            [[ $(cat /var/lib/parcel-spool/count) -gt $before ]] || fail 'persistent processing count did not advance'
            rm -f "/var/spool/parcel-spool/out/$name.result"
            return
        fi
        sleep 0.25
    done
    fail 'spool fixture was not processed'
}
systemctl is-active --quiet parcel-spool.service || fail 'parcel-spool is not running'
probe first
systemctl restart parcel-spool.service || fail 'parcel-spool failed to restart'
probe restart
echo 'parcel-spool is configured and processing'
