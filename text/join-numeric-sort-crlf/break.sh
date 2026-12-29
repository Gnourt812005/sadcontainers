#!/usr/bin/env bash
# SPOILER: seed the exports and a merge that orders keys numerically.
set -euo pipefail

mkdir -p /srv/reconcile
cd /srv/reconcile
cat > accounts.tsv <<'DATA'
10
2
01
1
A7
a7
30
DATA
# The supplier export uses CRLF, including on its final record.
printf '2\tvalve\r\n10\tpump\r\n01\tgasket\r\n1\tseal\r\nA7\tmotor\r\na7\tfilter\r\n99\tspare\r\n' > details.tsv
cat > build-report <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
join --nocheck-order -t $'\t' \
  <(sort -t $'\t' -k1,1n accounts.tsv) \
  <(sort -t $'\t' -k1,1n details.tsv) > report.tsv
SCRIPT
chmod 755 build-report
./build-report
