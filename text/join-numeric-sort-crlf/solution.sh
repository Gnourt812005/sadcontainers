#!/usr/bin/env bash
# SPOILER: join needs matching lexical ordering and clean record endings.
set -euo pipefail
cat > /srv/reconcile/build-report <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
join -t $'\t' \
  <(sort -t $'\t' -k1,1 accounts.tsv) \
  <(sed 's/\r$//' details.tsv | sort -t $'\t' -k1,1) > report.tsv
SCRIPT
chmod 755 /srv/reconcile/build-report
cd /srv/reconcile
./build-report
