#!/usr/bin/env bash
# SPOILER: make the alias absolute and restore the reachable IPv6 address.
set -euo pipefail
sed -i 's/events IN AAAA ::2/events IN AAAA ::1/; s/IN CNAME web$/IN CNAME web.lab.test./' /var/lib/knot/lab.test.zone
systemctl restart knot
