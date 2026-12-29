#!/usr/bin/env bash
# SPOILER: inspect the restored base tables and query the actual views as the reporting user.
set -euo pipefail
fail() { echo "$1"; exit 1; }
query() { mysql --batch --skip-column-names "$@" 2>/dev/null; }

systemctl is-active --quiet mariadb || fail 'the database service is not running'
# Check object kinds, column order, types, nullability and primary keys as well as data.
shape=$(query -e "SELECT TABLE_SCHEMA,TABLE_NAME,COLUMN_NAME,COLUMN_TYPE,IS_NULLABLE,COLUMN_KEY FROM information_schema.COLUMNS WHERE (TABLE_SCHEMA='dispatch' AND TABLE_NAME='shipments') OR (TABLE_SCHEMA='billing' AND TABLE_NAME='invoices') ORDER BY TABLE_SCHEMA,TABLE_NAME,ORDINAL_POSITION") || fail 'cannot inspect table definitions'
expected_shape=$(printf 'billing\tinvoices\tid\tint(11)\tNO\tPRI\nbilling\tinvoices\tcustomer\tvarchar(40)\tNO\t\nbilling\tinvoices\tamount\tdecimal(10,2)\tNO\t\ndispatch\tshipments\tid\tint(11)\tNO\tPRI\ndispatch\tshipments\tdestination\tvarchar(40)\tNO\t\ndispatch\tshipments\tparcels\tint(11)\tNO\t')
[[ $shape == "$expected_shape" ]] || fail 'table definitions do not match the manifest'
# Binary ordering keeps underscore-containing view names in the same order as
# the expected output, regardless of information_schema's text collation.
objects=$(query -e "SELECT TABLE_SCHEMA,TABLE_NAME,TABLE_TYPE FROM information_schema.TABLES WHERE (TABLE_SCHEMA='dispatch' AND TABLE_NAME IN ('shipments','shipment_report')) OR (TABLE_SCHEMA='billing' AND TABLE_NAME IN ('invoices','invoice_report')) ORDER BY BINARY TABLE_SCHEMA,BINARY TABLE_NAME") || fail 'cannot inspect database objects'
expected_objects=$(printf 'billing\tinvoice_report\tVIEW\nbilling\tinvoices\tBASE TABLE\ndispatch\tshipment_report\tVIEW\ndispatch\tshipments\tBASE TABLE')
[[ $objects == "$expected_objects" ]] || fail 'the expected tables and views are missing'
rows=$(query -e "SELECT id,destination,parcels FROM dispatch.shipments ORDER BY id; SELECT id,customer,amount FROM billing.invoices ORDER BY id") || fail 'cannot read restored tables'
expected_rows=$(printf '101\tNorth\t4\n102\tWest\t7\n103\tNorth\t2\n201\tAcorn\t120.50\n202\tBirch\t75.00\n203\tAcorn\t29.50')
[[ $rows == "$expected_rows" ]] || fail 'restored table records do not match the manifest'
reports=$(query --user=report_reader --password=report-local -e "SELECT destination,shipments,parcels FROM dispatch.shipment_report ORDER BY destination; SELECT customer,invoices,total FROM billing.invoice_report ORDER BY customer") || fail 'the reporting account cannot query both views'
expected_reports=$(printf 'North\t2\t6\nWest\t1\t7\nAcorn\t2\t150.00\nBirch\t1\t75.00')
[[ $reports == "$expected_reports" ]] || fail 'reporting views return incorrect rows or totals'
# A transaction checks that the reports respond to their underlying tables.
probe=$(query -e "START TRANSACTION; INSERT INTO dispatch.shipments VALUES (9999,'North',3); INSERT INTO billing.invoices VALUES (9999,'Acorn',1.25); SELECT destination,shipments,parcels FROM dispatch.shipment_report WHERE destination='North'; SELECT customer,invoices,total FROM billing.invoice_report WHERE customer='Acorn'; ROLLBACK") || fail 'reporting views cannot be tested against new records'
expected_probe=$(printf 'North\t3\t9\nAcorn\t3\t151.25')
[[ $probe == "$expected_probe" ]] || fail 'reporting views do not reflect the underlying records'
echo 'restored tables and reporting views match the archive' 
