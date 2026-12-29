#!/usr/bin/env bash
# SPOILER: seeds a valid inventory with two import-drift errors.
set -euo pipefail

mkdir -p /opt/inventory
rm -f /opt/inventory/inventory.db
sqlite3 /opt/inventory/inventory.db <<'SQL'
PRAGMA foreign_keys = ON;
CREATE TABLE warehouses (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE
);
CREATE TABLE items (
  id INTEGER PRIMARY KEY,
  sku TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity >= 0),
  warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
  active INTEGER NOT NULL CHECK (active IN (0, 1))
);
INSERT INTO warehouses VALUES (1, 'North Depot'), (2, 'Riverside Store'), (3, 'Central Annex');
INSERT INTO items VALUES
  (101, 'AX-14', 'Adjustable wrench', 8, 1, 1),
  (102, 'BX-20', 'Copper fittings', 0, 2, 1),
  (103, 'CX-31', 'Safety gloves', 23, 3, 1),
  (104, 'DX-08', 'Pipe cutter', 4, 2, 1),
  (105, 'EX-52', 'Valve seals', 12, 1, 1);
SQL

cat > /opt/inventory/import-manifest.tsv <<'MANIFEST'
sku	active	warehouse_id
AX-14	1	1
BX-20	1	2
CX-31	1	3
DX-08	1	2
EX-52	1	1
MANIFEST

cat > /opt/inventory/report.py <<'PYTHON'
#!/usr/bin/env python3
import sqlite3

DB = "/opt/inventory/inventory.db"
with sqlite3.connect(DB) as db:
    rows = db.execute("""
        SELECT i.sku, i.name, w.name, i.quantity
        FROM items AS i JOIN warehouses AS w ON w.id = i.warehouse_id
        WHERE i.active = 1 AND i.quantity > 0
        ORDER BY i.sku
    """)
    print("sku\titem\twarehouse\tquantity")
    for row in rows:
        print("\t".join(map(str, row)))
PYTHON
chmod 755 /opt/inventory/report.py
sha256sum /opt/inventory/report.py | cut -d ' ' -f 1 > /opt/inventory/report.sha256

# These valid values create plausible drift: one stocked row is hidden,
# and one active row points to a different existing warehouse.
sqlite3 /opt/inventory/inventory.db <<'SQL'
UPDATE items SET active = 0 WHERE sku = 'AX-14';
UPDATE items SET warehouse_id = 3 WHERE sku = 'DX-08';
SQL
