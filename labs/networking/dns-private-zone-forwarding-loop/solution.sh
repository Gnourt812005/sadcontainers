#!/usr/bin/env bash
# SPOILER: forward to the authority, load the maintained zone, and update its address.
set -euo pipefail

sed -i 's/forward-addr: 127\.0\.0\.1@11553/forward-addr: 127.0.0.1@11653/' /etc/cedar/cache.conf
sed -i 's|/etc/cedar/archive/cedar.test.zone|/etc/cedar/zones/cedar.test.zone|' /etc/cedar/authority.conf
sed -i -e 's/127\.0\.0\.43/127.0.0.42/' -e 's/2026122201/2026122202/' /etc/cedar/zones/cedar.test.zone
unbound-checkconf /etc/cedar/cache.conf
named-checkconf /etc/cedar/authority.conf
named-checkzone cedar.test /etc/cedar/zones/cedar.test.zone
systemctl restart cedar-authority.service cedar-cache.service
