#!/usr/bin/env bash
# SPOILER: seed the replica set, then introduce address and ownership drift.
set -euo pipefail
c1="${LAB_PROJECT}_mongo1_1"
c3="${LAB_PROJECT}_mongo3_1"
cat > init-replica.js <<'JS'
rs.initiate({_id: "harbor", members: [{_id: 0, host: "mongo1:27017"}]})
JS
for i in {1..60}; do
  if podman exec "$c1" mongosh --quiet --host localhost --eval 'quit(db.adminCommand({ping:1}).ok === 1 ? 0 : 1)' >/dev/null 2>&1; then break; fi
  sleep 1
done
podman exec -i "$c1" mongosh --quiet --host localhost < init-replica.js
for i in {1..60}; do
  if podman exec "$c1" mongosh --quiet --host localhost --eval 'quit(db.hello().isWritablePrimary ? 0 : 1)' >/dev/null 2>&1; then break; fi
  sleep 1
done
podman exec "$c1" mongosh --quiet --host localhost --eval 'db.getSiblingDB("harbor_data").inventory.insertMany([{_id:"buoy", quantity:12},{_id:"rope", quantity:7}], {writeConcern:{w:"majority",wtimeout:10000}})'
# A stopped member retains a data directory owned by a retired UID.
podman stop -t 5 "$c3" >/dev/null
podman run --rm --user 0 --label io.github.platform-engineer.labs=1 --volumes-from "$c3" docker.io/library/mongo:7.0 chown -R 12345:12345 /data/db
podman start "$c3" >/dev/null
# The port numbers are host-facing values, not the ports on the compose network.
podman exec "$c1" mongosh --quiet --host localhost --eval 'let c=rs.conf(); c.members.push({_id:1,host:"mongo2:8918"},{_id:2,host:"mongo3:8919"}); rs.reconfig(c, {force:true})'
