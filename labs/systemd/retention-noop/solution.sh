#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Fixing only the script is not enough: the drop-in still sends the job to
# the archive, so remove it too. Then reload so systemd rereads the unit.
rm -f /etc/systemd/system/prune-outbox.service.d/local.conf
rmdir /etc/systemd/system/prune-outbox.service.d
# Age is the file's modification time, not its ctime (which any chmod or
# restore changes).
sed -i 's/-ctime +/-mtime +/' /usr/local/sbin/prune-outbox
systemctl daemon-reload
