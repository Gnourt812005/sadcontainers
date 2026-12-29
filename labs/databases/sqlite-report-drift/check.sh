#!/usr/bin/env bash
# SPOILER: checks report output, integrity, unrelated data, and program identity.
set -euo pipefail

db=/opt/inventory/inventory.db
manifest=/opt/inventory/import-manifest.tsv
report=/opt/inventory/report.py
# The report includes only active items with positive stock.
expected=$'sku\titem\twarehouse\tquantity\nAX-14\tAdjustable wrench\tNorth Depot\t8\nCX-31\tSafety gloves\tCentral Annex\t23\nDX-08\tPipe cutter\tRiverside Store\t4\nEX-52\tValve seals\tNorth Depot\t12'

[[ -f $db && -f $manifest && -x $report ]] || { echo "inventory files are missing"; exit 1; }
manifest_rows=$(tail -n +2 "$manifest")
want_manifest=$'AX-14\t1\t1\nBX-20\t1\t2\nCX-31\t1\t3\nDX-08\t1\t2\nEX-52\t1\t1'
[[ $manifest_rows == "$want_manifest" ]] || { echo "the import manifest changed"; exit 1; }
[[ "$(sha256sum "$report" | cut -d ' ' -f 1)" == "$(cat /opt/inventory/report.sha256)" ]] || { echo "the report program changed"; exit 1; }
actual=$(python3 "$report") || { echo "the report did not run"; exit 1; }
[[ $actual == "$expected" ]] || { echo "report mapping or quantities do not match the manifest"; exit 1; }

fk=$(sqlite3 "$db" 'PRAGMA foreign_key_check;')
[[ -z $fk ]] || { echo "foreign-key integrity check failed"; exit 1; }
# Compare all rows except the two that the manifest authorizes to repair.
unrelated=$(sqlite3 -separator '|' "$db" "SELECT id,sku,name,quantity,warehouse_id,active FROM items WHERE sku NOT IN ('AX-14','DX-08') ORDER BY id;")
want=$'102|BX-20|Copper fittings|0|2|1\n103|CX-31|Safety gloves|23|3|1\n105|EX-52|Valve seals|12|1|1'
[[ $unrelated == "$want" ]] || { echo "unrelated inventory records changed"; exit 1; }
warehouses=$(sqlite3 -separator '|' "$db" 'SELECT id,name FROM warehouses ORDER BY id;')
want_warehouses=$'1|North Depot\n2|Riverside Store\n3|Central Annex'
[[ $warehouses == "$want_warehouses" ]] || { echo "warehouse records changed"; exit 1; }
