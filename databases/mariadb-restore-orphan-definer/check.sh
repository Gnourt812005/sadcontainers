#!/usr/bin/env bash
# SPOILER: check persistence, actual restored data and view, neighboring data, and enforced authentication.
set -uo pipefail
fail() { echo "$1"; exit 1; }
systemctl restart mariadb >/dev/null 2>&1 || fail 'MariaDB could not restart'
systemctl is-active --quiet mariadb || fail 'MariaDB is not active'
report() { mariadb --defaults-file=/etc/reporting.cnf --batch --skip-column-names "$@"; }
audit() { mariadb --defaults-file=/root/.audit-client.cnf --batch --skip-column-names "$@"; }
# Use a bad password to reject recovery modes that bypass account authentication.
if mariadb --no-defaults --protocol=socket -u reporter --password=incorrect -e 'SELECT 1' >/dev/null 2>&1; then
  fail 'MariaDB accepts an incorrect password'
fi
[[ $(report -e 'SELECT @@skip_grant_tables' 2>/dev/null) == 0 ]] || fail 'normal authentication is not enabled'
[[ $(report -e "SELECT TABLE_TYPE FROM information_schema.TABLES WHERE TABLE_SCHEMA='history' AND TABLE_NAME='region_summary'" 2>/dev/null) == VIEW ]] || fail 'the summary view is missing'
[[ $(report -e 'SELECT id, region, amount FROM history.sales ORDER BY id' 2>/dev/null) == $'1\teast\t120\n2\twest\t75\n3\teast\t45\n4\tnorth\t60\n5\twest\t25' ]] || fail 'historical records do not match the archive'
[[ $(report -e 'SELECT region, total FROM history.region_summary ORDER BY region' 2>/dev/null) == "$(cat /srv/recovery/summary.tsv)" ]] || fail 'reporting cannot read the expected summary'
[[ $(audit -e 'SELECT id, item, quantity FROM operations.inventory ORDER BY id' 2>/dev/null) == $'1\tpaper\t17\n2\tlabels\t8\n3\tboxes\t24' ]] || fail 'the neighboring inventory has changed or is inaccessible'
echo 'Historical reporting is restored.'
