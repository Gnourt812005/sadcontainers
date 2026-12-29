#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Asks the database the way the app would: as user learner, over the local socket.
cd /
expected=$(cat /root/.pg-wont-listen.expected)
for _ in $(seq 1 18); do
  got=$(runuser -u learner -- psql -X -At -d shop \
        -c "SELECT value FROM app_settings WHERE key = 'catalog_version'" 2>&1 || true)
  [[ $got == "$expected" ]] && exit 0
  sleep 0.5
done
echo "could not read the shop database as learner: ${got:-no answer}"
exit 1
