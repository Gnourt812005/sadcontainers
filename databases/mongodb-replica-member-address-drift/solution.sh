#!/usr/bin/env bash
# SPOILER: restore the data directory ownership and the replica set network addresses.
set -euo pipefail
c1="${LAB_PROJECT}_mongo1_1"
c3="${LAB_PROJECT}_mongo3_1"
# The failing container may already have exited; repair its named volume from another service.
podman run --rm --user 0 --label io.github.platform-engineer.labs=1 --volumes-from "$c3" docker.io/library/mongo:7.0 chown -R 999:999 /data/db
podman restart -t 5 "$c3" >/dev/null
podman exec "$c1" mongosh --quiet --host localhost --eval 'let c=rs.conf(); c.members.find(m=>m._id===1).host="mongo2:27017"; c.members.find(m=>m._id===2).host="mongo3:27017"; rs.reconfig(c,{force:true})'

# Wait for the election and initial synchronization before handing back the lab.
for i in {1..120}; do
  if podman exec "$c1" mongosh --quiet --host localhost --eval 'let s=rs.status(); quit(s.members.filter(m=>m.state===1 && m.health===1).length===1 && s.members.filter(m=>m.state===2 && m.health===1).length===2 ? 0 : 1)' >/dev/null 2>&1; then exit 0; fi
  sleep 1
done
echo 'replica set did not become healthy' >&2
exit 1
