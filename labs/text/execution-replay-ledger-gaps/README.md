# execution-replay-ledger-gaps: missing execution records

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, financial, data-processing

A delivery interruption left the trading execution ledger incomplete. The authoritative event journal is in `/srv/reconcile/journal.tsv`; the ledger is `/srv/reconcile/executions.tsv`. Both are tab-separated and include column headers.

**Task:** restore the ledger so it contains every authoritative trading-day and execution-ID pair exactly once. Preserve existing valid ledger rows and the input journal unchanged.

Check: `make lab-check NAME=execution-replay-ledger-gaps` (from the repo root, on your host).
