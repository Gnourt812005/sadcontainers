#!/usr/bin/env bash
# SPOILER: seed an export with stale product codes and repeated receipt rows.
set -euo pipefail
mkdir -p /srv/reconcile /root/receipt-label-audit
cat > /srv/reconcile/shipments.tsv <<'DATA'
warehouse	shipment_ref	product_code
DATA
# Use actual tabs in the fixture so standard text tools can join the columns.
printf '%s\n' \
  $'north\tSH-104\tP-APPLE' \
  $'south\tSH-104\tP-PEAR' \
  $'north\tSH-205\tP-PLUM' \
  $'south\tSH-205\tP-APPLE' \
  $'west\tSH-104\tP-LIME' \
  $'west\tSH-311\tP-PEAR' \
  $'north\tSH-311\tP-LIME' \
  $'south\tSH-422\tP-PLUM' >> /srv/reconcile/shipments.tsv
printf '%s\n' \
  $'receipt_id\twarehouse\tshipment_ref\tproduct_code' \
  $'R-009\tsouth\tSH-104\tP-APPLE' \
  $'R-002\tnorth\tSH-104\tP-APPLE' \
  $'R-014\twest\tSH-104\tP-PEAR' \
  $'R-005\tnorth\tSH-205\tP-APPLE' \
  $'R-009\tsouth\tSH-104\tP-APPLE' \
  $'R-011\tsouth\tSH-205\tP-APPLE' \
  $'R-003\twest\tSH-311\tP-PEAR' \
  $'R-005\tnorth\tSH-205\tP-APPLE' \
  $'R-020\tnorth\tSH-311\tP-PEAR' \
  $'R-017\tsouth\tSH-422\tP-PLUM' \
  $'R-021\twest\tSH-104\tP-LIME' > /srv/reconcile/receipts.tsv
# Keep integrity evidence separate from the learner's output directory.
sha256sum /srv/reconcile/shipments.tsv /srv/reconcile/receipts.tsv > /root/receipt-label-audit/inputs.sha256
chown -R learner:learner /srv/reconcile
