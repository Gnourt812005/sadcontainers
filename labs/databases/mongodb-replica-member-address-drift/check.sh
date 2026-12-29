#!/usr/bin/env bash
# SPOILER: check replica health, durable data, and replication before and after recreation.
set -euo pipefail
fail() { echo "$1"; exit 1; }
expected='rs.initiate({_id: "harbor", members: [{_id: 0, host: "mongo1:27017"}]})'
[[ -f init-replica.js ]] && [[ $(cat init-replica.js) == "$expected" ]] || fail 'the initialization script was changed or removed'

mongo() {
  local member=$1 js=$2
  podman exec "${LAB_PROJECT}_${member}_1" mongosh --quiet --host localhost --eval "$js" >/dev/null 2>&1
}

# Require a real voting replica set with the expected members, all healthy.
healthy='let s=rs.status(), c=rs.conf(); let names=c.members.map(m=>m.host).sort().join(","); quit(names==="mongo1:27017,mongo2:27017,mongo3:27017" && c.members.length===3 && c.members.every(m=>m.votes===1 && m.priority>0 && !m.arbiterOnly) && s.members.length===3 && s.members.filter(m=>m.state===1 && m.health===1).length===1 && s.members.filter(m=>m.state===2 && m.health===1).length===2 ? 0 : 1)'
find_primary() {
  local member
  for member in mongo1 mongo2 mongo3; do
    if mongo "$member" 'quit(db.hello().isWritablePrimary ? 0 : 1)'; then
      primary=$member
      return 0
    fi
  done
  return 1
}
verify_round() {
  local deadline=$((SECONDS + $1)) member token
  until find_primary && mongo "$primary" "$healthy"; do
    (( SECONDS < deadline )) || return 1
    sleep 2
  done
  token="$(date +%s)-$$-$RANDOM"
  mongo "$primary" "let d=db.getSiblingDB('harbor_data'); let r=d.probes.insertOne({_id:'$token'}, {writeConcern:{w:'majority',wtimeout:10000}}); quit(r.acknowledged ? 0 : 1)" || return 1
  for member in mongo1 mongo2 mongo3; do
    deadline=$((SECONDS + 30))
    until mongo "$member" "db.getMongo().setReadPref('secondaryPreferred'); let d=db.getSiblingDB('harbor_data'); quit(d.inventory.countDocuments({_id:'buoy',quantity:12})===1 && d.inventory.countDocuments({_id:'rope',quantity:7})===1 && d.inventory.countDocuments({})===2 && d.probes.countDocuments({_id:'$token'})===1 ? 0 : 1)"; do
      (( SECONDS < deadline )) || return 1
      sleep 2
    done
  done
}
# Fail promptly on the broken lab; allow recovery time after a correct repair.
verify_round 9 || fail 'replica health or replicated data is incorrect'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null 2>&1 || fail 'stack recreation failed'
verify_round 90 || fail 'replica health or replicated data did not survive recreation'
echo 'replica set and data are healthy after recreation'
