#!/usr/bin/env bash
# SPOILER: install a local package with inaccessible state, then mask its service.
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/DEBIAN" "$work/usr/local/libexec" "$work/lib/systemd/system" /opt/parcel-packages
cat > "$work/DEBIAN/control" <<'CONTROL'
Package: parcel-spool
Version: 1.0-1
Section: admin
Priority: optional
Architecture: all
Maintainer: Lab Operations <ops@example.invalid>
Description: Local parcel spool processor
CONTROL
cat > "$work/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -e
if [ "$1" = configure ]; then
    id parcelspool >/dev/null 2>&1 || useradd --system --user-group --no-create-home --shell /usr/sbin/nologin parcelspool
    install -d -o parcelspool -g parcelspool -m 0750 /var/spool/parcel-spool /var/spool/parcel-spool/in /var/spool/parcel-spool/out
    install -d -m 0750 /var/lib/parcel-spool
    if [ ! -e /var/lib/parcel-spool/count ]; then
        runuser -u parcelspool -- sh -c 'printf "0\n" > /var/lib/parcel-spool/count'
    fi
    systemctl daemon-reload
    systemctl enable parcel-spool.service
fi
POSTINST
chmod 755 "$work/DEBIAN/postinst"
cat > "$work/usr/local/libexec/parcel-spool" <<'PROCESSOR'
#!/bin/sh
set -eu
while :; do
    for job in /var/spool/parcel-spool/in/*.job; do
        [ -f "$job" ] || continue
        name=${job##*/}
        name=${name%.job}
        tr '[:lower:]' '[:upper:]' < "$job" > "/var/spool/parcel-spool/out/$name.tmp"
        count=$(cat /var/lib/parcel-spool/count)
        printf '%s\n' "$((count + 1))" > /var/lib/parcel-spool/count
        mv "/var/spool/parcel-spool/out/$name.tmp" "/var/spool/parcel-spool/out/$name.result"
        rm -f "$job"
    done
    sleep 0.2
done
PROCESSOR
chmod 755 "$work/usr/local/libexec/parcel-spool"
cat > "$work/lib/systemd/system/parcel-spool.service" <<'UNIT'
[Unit]
Description=Parcel spool processor

[Service]
User=parcelspool
Group=parcelspool
ExecStart=/usr/local/libexec/parcel-spool
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
dpkg-deb --build "$work" /opt/parcel-packages/parcel-spool_1.0-1_all.deb >/dev/null
install -d -o root -g root -m 0750 /var/lib/parcel-spool
# The post-install failure leaves dpkg's real half-configured state for investigation.
if dpkg -i /opt/parcel-packages/parcel-spool_1.0-1_all.deb; then
    echo 'package unexpectedly configured' >&2
    exit 1
fi
systemctl mask parcel-spool.service
