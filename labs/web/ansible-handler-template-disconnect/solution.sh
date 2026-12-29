#!/usr/bin/env bash
# SPOILER: reconnect the notification and remove the host's obsolete destination override.
set -euo pipefail
sed -i 's/notify: Reload web server/notify: Reload nginx/' /srv/harbor-deploy/roles/site/tasks/main.yml
sed -i 's|site_root: /srv/harbor/archive|site_root: /srv/harbor/public|' /srv/harbor-deploy/host_vars/harbor.yml
cd /srv/harbor-deploy
ansible-playbook site.yml
