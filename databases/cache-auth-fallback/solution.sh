#!/usr/bin/env bash
# SPOILER: restore the active identity and grant its application's key namespace.
set -euo pipefail

sed -i 's/^CACHE_USERNAME=.*/CACHE_USERNAME=metrics-api/' /etc/default/metrics-api
sed -i 's/~reports:\*/~metrics:*/' /etc/redis/users.acl
systemctl restart redis-server.service metrics-api.service
