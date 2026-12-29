#!/usr/bin/env bash
# SPOILER: prepare incompatible dumps and a reporting account on the destination.
set -euo pipefail

systemctl enable --now mariadb
mkdir -p /srv/restore
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat > "$work/dispatch.sql" <<'SQL'
CREATE DATABASE IF NOT EXISTS dispatch CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE dispatch;
CREATE TABLE shipments (id INT PRIMARY KEY, destination VARCHAR(40) NOT NULL, parcels INT NOT NULL);
INSERT INTO shipments VALUES (101,'North',4),(102,'West',7),(103,'North',2);
CREATE DEFINER=`archive_report`@`localhost` SQL SECURITY DEFINER VIEW shipment_report AS
  SELECT destination, COUNT(*) AS shipments, SUM(parcels) AS parcels FROM shipments GROUP BY destination;
SQL
cat > "$work/billing.sql" <<'SQL'
CREATE DATABASE IF NOT EXISTS billing CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE billing;
CREATE TABLE invoices (id INT PRIMARY KEY, customer VARCHAR(40) NOT NULL, amount DECIMAL(10,2) NOT NULL);
INSERT INTO invoices VALUES (201,'Acorn',120.50),(202,'Birch',75.00),(203,'Acorn',29.50);
CREATE SQL SECURITY DEFINER VIEW invoice_report AS
  SELECT customer, COUNT(*) AS invoices, SUM(amount) AS total FROM invoices GROUP BY customer;
SQL
tar -C "$work" -czf /srv/restore/reporting-backup.tar.gz dispatch.sql billing.sql
cat > /srv/restore/table-manifest.txt <<'MANIFEST'
dispatch.shipments: id INT primary key, destination VARCHAR(40) NOT NULL, parcels INT NOT NULL
  101 | North | 4
  102 | West  | 7
  103 | North | 2
billing.invoices: id INT primary key, customer VARCHAR(40) NOT NULL, amount DECIMAL(10,2) NOT NULL
  201 | Acorn | 120.50
  202 | Birch | 75.00
  203 | Acorn | 29.50
MANIFEST
mysql <<'SQL'
CREATE USER IF NOT EXISTS 'report_reader'@'localhost' IDENTIFIED BY 'report-local';
GRANT SELECT ON dispatch.* TO 'report_reader'@'localhost';
GRANT SELECT ON billing.* TO 'report_reader'@'localhost';
SQL
