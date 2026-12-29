#!/usr/bin/env bash
# SPOILER: creates a journal with replayed executions and an incomplete ledger.
set -euo pipefail

mkdir -p /srv/reconcile /root/reconcile-baseline
cat > /srv/reconcile/journal.tsv <<'DATA'
event_type	trading_day	execution_id	instrument	quantity	price
ORDER_UPDATE	2026-11-18	ORD-701	ALFA	0	0
EXECUTION	2026-11-18	EX-104	ALFA	100	42.10
EXECUTION	2026-11-18	EX-105	BETA	25	18.75
EXECUTION	2026-11-18	EX-104	ALFA	100	42.10
ORDER_UPDATE	2026-11-18	EX-106	GAMMA	0	0
EXECUTION	2026-11-18	EX-106	GAMMA	40	9.25
EXECUTION	2026-11-19	EX-104	ALFA	60	42.35
ORDER_UPDATE	2026-11-19	ORD-702	BETA	0	0
EXECUTION	2026-11-19	EX-107	BETA	80	18.80
EXECUTION	2026-11-19	EX-108	DELTA	10	101.50
EXECUTION	2026-11-19	EX-107	BETA	80	18.80
EXECUTION	2026-11-20	EX-105	BETA	30	18.90
EXECUTION	2026-11-20	EX-109	ALFA	120	42.00
ORDER_UPDATE	2026-11-20	EX-110	DELTA	0	0
EXECUTION	2026-11-20	EX-110	DELTA	15	101.25
DATA
cat > /srv/reconcile/executions.tsv <<'DATA'
trading_day	execution_id	instrument	quantity	price
2026-11-18	EX-104	ALFA	100	42.10
2026-11-18	EX-106	GAMMA	40	9.25
2026-11-19	EX-107	BETA	80	18.80
2026-11-20	EX-105	BETA	30	18.90
DATA
cp /srv/reconcile/journal.tsv /root/reconcile-baseline/journal.tsv
cp /srv/reconcile/executions.tsv /root/reconcile-baseline/executions.tsv
chmod 755 /srv/reconcile
chmod 644 /srv/reconcile/*.tsv
