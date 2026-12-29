#!/usr/bin/env bash
# SPOILER: select the deployed index and put the specific redirect first.
set -euo pipefail
sed -i 's/DirectoryIndex landing.html/DirectoryIndex welcome.html/' /etc/apache2/sites-available/docs.conf
sed -i '/RedirectMatch 302 \^\/previous(\.\*)\$ \/archive\$1/d' /etc/apache2/sites-available/docs.conf
sed -i '\|Redirect 302 /previous-health /service-health/|a\    RedirectMatch 302 ^/previous(.*)$ /archive$1' /etc/apache2/sites-available/docs.conf
apache2ctl -t
systemctl restart apache2
