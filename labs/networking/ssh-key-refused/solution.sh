#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# sshd -T prints the effective config; the drop-in is the one that disables key auth.
# Re-enable it (the file stays, so the hardening intent is documented), fix the dir mode, reload sshd.
sed -i 's/^PubkeyAuthentication no/PubkeyAuthentication yes/' /etc/ssh/sshd_config.d/60-hardening.conf
chmod 0700 /home/deploy/.ssh
systemctl restart ssh
