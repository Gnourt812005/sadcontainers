#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Polls for up to ~9 s, since nginx may need a moment after a reload.
ok=0
for _ in $(seq 18); do
  resp=$(curl -s -i --max-time 2 http://localhost/ || true)
  status=$(head -n1 <<<"$resp" | tr -d '\r')
  # The wiki's own block must answer: a copied page in the default root has no marker.
  if grep -q ' 200 ' <<<"$status" && grep -q 'Team wiki: deploy runbook index' <<<"$resp" \
     && grep -qi '^x-served-by: team-wiki' <<<"$resp"; then
    ok=1; break
  fi
  sleep 0.5
done
if (( ok )); then exit 0; fi
echo "localhost does not serve the team wiki (got: ${status:-no answer})"
exit 1
