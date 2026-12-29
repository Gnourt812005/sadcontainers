#!/usr/bin/env bash
# SPOILER: restores the active client route, identity, key lookup and command policy.
set -euo pipefail

sed -i -e 's/Port 2266/Port 2267/' \
  -e 's@IdentityFile ~/.ssh/id_ed25519_retired@IdentityFile ~/.ssh/id_ed25519@' \
  /home/maintbot/.ssh/conf.d/maintenance.conf
sed -i 's@AuthorizedKeysFile .ssh/authorized_keys.prev@AuthorizedKeysFile .ssh/authorized_keys@' \
  /etc/ssh/maintenance_sshd_config
sed -i '/^[[:space:]]*ForceCommand /d' /etc/ssh/maintenance_sshd_config.d/40-maintbot.conf
/usr/sbin/sshd -t -f /etc/ssh/maintenance_sshd_config
systemctl restart maintenance-sshd.service
