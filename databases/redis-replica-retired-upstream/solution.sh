#!/usr/bin/env bash
# SPOILER: persist the active upstream and its current replication credential.
set -euo pipefail
sed -i 's/^replicaof .*/replicaof 127.0.0.1 7412/; s/^masterauth .*/masterauth harbor-active-47/' /etc/redis/lab/replica.conf
systemctl restart redis-lab-replica.service
