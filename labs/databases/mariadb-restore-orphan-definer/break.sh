#!/usr/bin/env bash
# SPOILER: lock administrative login and supply a dump with an orphaned view definer.
set -euo pipefail

systemctl start mariadb
mkdir -p /srv/recovery
cat > /srv/recovery/history.sql <<'SQL'
CREATE DATABASE IF NOT EXISTS history;
USE history;
CREATE TABLE sales (id INT PRIMARY KEY, region VARCHAR(30) NOT NULL, amount INT NOT NULL);
INSERT INTO sales VALUES (1,'east',120),(2,'west',75),(3,'east',45),(4,'north',60),(5,'west',25);
CREATE ALGORITHM=UNDEFINED DEFINER=`archive_owner`@`localhost` SQL SECURITY DEFINER VIEW region_summary AS
  SELECT region, SUM(amount) AS total FROM sales GROUP BY region;
SQL
cat > /srv/recovery/summary.tsv <<'EOF2'
east	165
north	60
west	100
EOF2
cat > /etc/reporting.cnf <<'EOF2'
[client]
user=reporter
password=reporting-local-42
protocol=socket
EOF2
chmod 644 /etc/reporting.cnf
cat > /root/.audit-client.cnf <<'EOF2'
[client]
user=lab_auditor
password=audit-local-72
protocol=socket
EOF2
chmod 600 /root/.audit-client.cnf
mariadb --no-defaults -u root <<'SQL'
CREATE DATABASE operations;
CREATE TABLE operations.inventory (id INT PRIMARY KEY, item VARCHAR(30) NOT NULL, quantity INT NOT NULL);
INSERT INTO operations.inventory VALUES (1,'paper',17),(2,'labels',8),(3,'boxes',24);
CREATE USER 'reporter'@'localhost' IDENTIFIED BY 'reporting-local-42';
GRANT SELECT ON history.* TO 'reporter'@'localhost';
CREATE USER 'lab_auditor'@'localhost' IDENTIFIED BY 'audit-local-72';
GRANT SELECT ON operations.* TO 'lab_auditor'@'localhost';
SQL
# Replace Debian's socket-based root login with an unknown password.
secret=$(cat /proc/sys/kernel/random/uuid)
mariadb --no-defaults -u root -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$secret')"
