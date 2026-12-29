#!/usr/bin/env bash
# SPOILER: installs four independent SSH configuration faults in a local maintenance path.
set -euo pipefail

id maintbot >/dev/null 2>&1 || useradd -m -s /bin/bash maintbot
# An unlocked account supports public keys even with UsePAM disabled. The server
# disallows both password mechanisms, including authentication with an empty one.
passwd -d maintbot >/dev/null
install -d -m 700 -o maintbot -g maintbot /home/maintbot/.ssh /home/maintbot/.ssh/conf.d
install -d -m 755 /etc/ssh/maintenance_sshd_config.d /run/sshd

for key in id_ed25519 id_ed25519_retired; do
  rm -f "/home/maintbot/.ssh/$key" "/home/maintbot/.ssh/$key.pub"
  ssh-keygen -q -t ed25519 -N '' -C "maintbot@depot-$key" -f "/home/maintbot/.ssh/$key"
done
cp /home/maintbot/.ssh/id_ed25519.pub /home/maintbot/.ssh/authorized_keys
: > /home/maintbot/.ssh/authorized_keys.prev
chmod 600 /home/maintbot/.ssh/authorized_keys /home/maintbot/.ssh/authorized_keys.prev

# A dedicated host key makes trust independent of the distribution's default sshd.
if [[ ! -f /etc/ssh/maintenance_host_ed25519_key ]]; then
  ssh-keygen -q -t ed25519 -N '' -f /etc/ssh/maintenance_host_ed25519_key
fi
read -r key_type key_body _ < /etc/ssh/maintenance_host_ed25519_key.pub
printf '[127.0.0.1]:2267 %s %s\n' "$key_type" "$key_body" > /home/maintbot/.ssh/known_hosts

cat > /home/maintbot/.ssh/config <<'CONFIG'
Include ~/.ssh/conf.d/*.conf

Host *
    BatchMode yes
    ConnectTimeout 2
    ConnectionAttempts 1
    StrictHostKeyChecking yes
    UserKnownHostsFile ~/.ssh/known_hosts
CONFIG
cat > /home/maintbot/.ssh/conf.d/maintenance.conf <<'CONFIG'
Host depot-maint
    HostName 127.0.0.1
    User maintbot
    Port 2266
    IdentityFile ~/.ssh/id_ed25519_retired
    IdentitiesOnly yes
CONFIG
chmod 600 /home/maintbot/.ssh/config /home/maintbot/.ssh/conf.d/maintenance.conf
chown -R maintbot:maintbot /home/maintbot/.ssh

cat > /etc/ssh/maintenance_sshd_config <<'CONFIG'
Port 2267
ListenAddress 127.0.0.1
HostKey /etc/ssh/maintenance_host_ed25519_key
PidFile /run/maintenance-sshd.pid
UsePAM no
PermitRootLogin no
AllowUsers maintbot
PubkeyAuthentication yes
AuthenticationMethods publickey
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
StrictModes yes
AuthorizedKeysFile .ssh/authorized_keys.prev
Subsystem sftp internal-sftp
LogLevel VERBOSE
Include /etc/ssh/maintenance_sshd_config.d/*.conf
CONFIG
cat > /etc/ssh/maintenance_sshd_config.d/40-maintbot.conf <<'CONFIG'
Match User maintbot
    ForceCommand internal-sftp
    AllowTcpForwarding no
    X11Forwarding no
    PermitTTY no
CONFIG
cat > /etc/systemd/system/maintenance-sshd.service <<'UNIT'
[Unit]
Description=Depot maintenance SSH listener
After=network.target

[Service]
Type=simple
ExecStartPre=/usr/sbin/sshd -t -f /etc/ssh/maintenance_sshd_config
ExecStart=/usr/sbin/sshd -D -e -f /etc/ssh/maintenance_sshd_config
Restart=on-failure
RestartSec=1

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now maintenance-sshd.service >/dev/null
