#!/usr/bin/env bash
# SPOILER: recover root access, restore the dump, and give its view a valid definer.
set -euo pipefail
systemctl stop mariadb
install -d -o mysql -g mysql /run/mysqld
setsid -f /usr/sbin/mariadbd --user=mysql --skip-grant-tables --skip-networking </dev/null >/tmp/mariadb-recovery.log 2>&1
for i in {1..40}; do
  if mariadb --no-defaults -u root -e 'SELECT 1' >/dev/null 2>&1; then break; fi
  sleep 0.1
done
mariadb --no-defaults -u root <<'SQL'
FLUSH PRIVILEGES;
ALTER USER 'root'@'localhost' IDENTIFIED VIA unix_socket;
SQL
mariadb-admin --no-defaults -u root shutdown
systemctl start mariadb
mariadb --no-defaults -u root < /srv/recovery/history.sql
mariadb --no-defaults -u root <<'SQL'
ALTER ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW history.region_summary AS
  SELECT region, SUM(amount) AS total FROM history.sales GROUP BY region;
SQL
