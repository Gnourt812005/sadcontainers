#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Log in as the learner: the key lives in the learner's home, and root has no key.
# BatchMode makes ssh fail instead of prompting, so only key auth can succeed.
out=$(runuser -u learner -- timeout 8 ssh -o BatchMode=yes -o ConnectTimeout=3 deploy@127.0.0.1 true 2>&1) \
  || { echo "key login as deploy still fails: $(tail -n1 <<<"$out")"; exit 1; }
