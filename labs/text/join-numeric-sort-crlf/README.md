# join-numeric-sort-crlf: missing reconciliation records

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash

The reconciliation report in `/srv/reconcile/report.tsv` omits identifiers that appear in both source exports, `accounts.tsv` and `details.tsv`.

**Task:** repair `/srv/reconcile/build-report` so that running it from `/srv/reconcile` produces `report.tsv` with exactly one tab-separated identifier and detail per matching identifier, in identifier order. Identifiers are case-sensitive strings, including any leading zeros. Preserve both source exports unchanged.

Check: `make lab-check NAME=join-numeric-sort-crlf` (from the repo root, on your host).
