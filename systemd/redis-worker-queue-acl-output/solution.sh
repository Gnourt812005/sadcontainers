#!/usr/bin/env bash
# SPOILER: restore the worker's queue, command grant, and output ownership.
set -euo pipefail
sed -i 's/^Environment=DOC_QUEUE=.*/Environment=DOC_QUEUE=docflow:pending/' \
    /etc/systemd/system/docflow-worker.service.d/queue.conf
sed -i '/^user worker /s/ -blmove/ +blmove/' /etc/docflow/users.acl
REDISCLI_AUTH=local-admin-46 redis-cli --user admin ACL LOAD >/dev/null
chown docworker:docworker /var/lib/docflow/results
chmod 750 /var/lib/docflow/results
systemctl daemon-reload
systemctl restart docflow-worker.service
