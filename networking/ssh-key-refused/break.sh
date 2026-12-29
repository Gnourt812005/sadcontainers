#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# Service account the deploy job logs in as.
id deploy >/dev/null 2>&1 || useradd -m -s /bin/bash deploy

# The learner's own key pair, created the way ssh-keygen does on a real admin account.
install -d -m 700 -o learner -g learner /home/learner/.ssh
[[ -f /home/learner/.ssh/id_ed25519 ]] || \
  runuser -u learner -- ssh-keygen -q -t ed25519 -N '' -f /home/learner/.ssh/id_ed25519

# Authorize the key for deploy. This part is correct.
install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
cat /home/learner/.ssh/id_ed25519.pub > /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh/authorized_keys
chmod 600 /home/deploy/.ssh/authorized_keys

# Trust the host key up front. BatchMode refuses the "Are you sure?" prompt,
# so without this the learner's ssh would fail for an unrelated reason.
echo "127.0.0.1 $(cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)" > /home/learner/.ssh/known_hosts
chown learner:learner /home/learner/.ssh/known_hosts

# Fault 1: sshd (StrictModes, on by default) ignores authorized_keys when any
# directory on its path is writable by others. Mode 777 on .ssh does exactly that.
chmod 0777 /home/deploy/.ssh

# Fault 2: a drop-in that turns public-key auth off. Debian's sshd_config
# includes sshd_config.d/*.conf first, so this value wins over the main file.
cat > /etc/ssh/sshd_config.d/60-hardening.conf <<'C'
# Hardening baseline for this host.
PubkeyAuthentication no
C

systemctl enable --now ssh
systemctl restart ssh
