# ledger-config-drift-replayed-reversals: holdings out of sync

**Level:** Hard · **Time:** 45m · **Tags:** linux-bash, bash, financial, systemd, data-processing

The `holdings.service` query endpoint at `http://127.0.0.1:8873/balances`
is unavailable. Its saved holdings also disagree with the delivery journals.
The operations data and journal format documentation are in `/srv/holdings-audit/`.

**Task:** restore the service under its dedicated `holdings` account and reconcile
`/srv/holdings-audit/balances.tsv` from all source journals. Keep the journals and
service program unchanged. Include every instrument, even those with a zero
balance, with one row each in ascending instrument order. The endpoint must serve
the reconciled snapshot after a service restart.

Check: `make lab-check NAME=ledger-config-drift-replayed-reversals` (from the repo root, on your host).
