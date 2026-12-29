#!/usr/bin/env bash
# SPOILER: applies the manifest's two intended values atomically.
set -euo pipefail
sqlite3 /opt/inventory/inventory.db <<'SQL'
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;
UPDATE items SET active = 1 WHERE sku = 'AX-14';
UPDATE items SET warehouse_id = 2 WHERE sku = 'DX-08';
COMMIT;
SQL
