#!/usr/bin/env bash
# SPOILER: both streams open the retired file, including an overriding audit setting.
set -euo pipefail

mkdir -p /etc/parcel-writer/conf.d /var/log/parcel-writer /var/spool/parcel-writer /var/lib/parcel-writer /usr/local/libexec
: > /var/log/parcel-writer/retired.log
: > /var/spool/parcel-writer/jobs.in
chmod 666 /var/spool/parcel-writer/jobs.in
cat > /etc/parcel-writer/writer.conf <<'CONF'
[writer]
primary = /var/log/parcel-writer/retired.log
audit = /var/log/parcel-writer/audit.log
include = /etc/parcel-writer/conf.d/site.conf
CONF
cat > /etc/parcel-writer/conf.d/site.conf <<'CONF'
[writer]
audit = /var/log/parcel-writer/retired.log
CONF
cat > /usr/local/libexec/parcel-writer <<'PY'
#!/usr/bin/python3
"""Read line-based jobs. SIGHUP reloads configuration and reopens outputs."""
import configparser
import signal
import time

CONFIG = '/etc/parcel-writer/writer.conf'
reload_requested = True

def request_reload(signum, frame):
    global reload_requested
    reload_requested = True

signal.signal(signal.SIGHUP, request_reload)
primary = audit = None
with open('/var/spool/parcel-writer/jobs.in', 'r') as jobs:
    while True:
        if reload_requested:
            reload_requested = False
            config = configparser.ConfigParser()
            config.read(CONFIG)
            config.read(config['writer']['include'])
            new_primary = open(config['writer']['primary'], 'a', buffering=1)
            new_audit = open(config['writer']['audit'], 'a', buffering=1)
            if primary is not None:
                primary.close()
                audit.close()
            primary, audit = new_primary, new_audit
        line = jobs.readline()
        if line:
            primary.write('job ' + line)
            audit.write('audit ' + line)
        else:
            time.sleep(0.1)
PY
chmod 755 /usr/local/libexec/parcel-writer
cat > /etc/systemd/system/parcel-writer.service <<'UNIT'
[Unit]
Description=Parcel job writer
[Service]
ExecStart=/usr/local/libexec/parcel-writer
ExecReload=/bin/kill -HUP $MAINPID
Restart=on-failure
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now parcel-writer.service >/dev/null
pid=$(systemctl show -p MainPID --value parcel-writer.service)
[[ $pid -gt 0 ]]
printf '%s %s\n' "$pid" "$(awk '{print $22}' "/proc/$pid/stat")" > /var/lib/parcel-writer/original-process
stat -c '%d:%i' /var/log/parcel-writer/retired.log > /var/lib/parcel-writer/retired-identity
