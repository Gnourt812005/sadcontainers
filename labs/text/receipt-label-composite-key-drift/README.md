# receipt-label-composite-key-drift: incorrect receipt labels

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, data-processing

A warehouse receipt export assigns some deliveries to the wrong product. The exported receipts are in `/srv/reconcile/receipts.tsv`, and the authoritative shipment records are in `/srv/reconcile/shipments.tsv`. Both are tab-separated files with a header.

**Task:** Write `/srv/reconcile/label-repairs.tsv` with one line per mislabeled receipt: its receipt identifier, a tab, and its authoritative product code. Sort the lines by receipt identifier. Do not include a header or change the input files.

Check: `make lab-check NAME=receipt-label-composite-key-drift` (from the repo root, on your host).
