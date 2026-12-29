#!/usr/bin/env bash
# SPOILER: allow Apache to connect and add only the shared template directory.
set -euo pipefail
sed -i 's/^listen.group = root$/listen.group = www-data/; s|^php_admin_value\[open_basedir\] = /srv/inventory$|php_admin_value[open_basedir] = /srv/inventory:/srv/shared-templates|' /etc/php/8.4/fpm/pool.d/www.conf
systemctl restart php8.4-fpm apache2
