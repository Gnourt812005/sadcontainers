#!/usr/bin/env bash
# SPOILER: authorize the current loopback destination and use it in the client.
set -euo pipefail
sed -i 's/PermitOpen cedar-node:9316/PermitOpen 127.0.0.1:9317/' /etc/ssh/sshd_config.d/40-relay.conf
sed -i 's/cedar-node:9317/127.0.0.1:9317/' /home/learner/.ssh/metrics.conf
sshd -t
systemctl restart ssh.service metrics-tunnel.service
