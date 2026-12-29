#!/usr/bin/env bash
# SPOILER: restore the effective client settings, backend unit, and account access.
set -euo pipefail

sed -i 's/^socket = .*/socket = \/run\/relay-backend\/control.sock/' /etc/relay/client.d/80-site.conf
sed -i 's/^protocol = .*/protocol = 2/' /etc/relay/client.ini
usermod -aG relay-access diagnostic
systemctl unmask relay-backend.service
systemctl enable --now relay-backend.service
