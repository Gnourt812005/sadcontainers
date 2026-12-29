#!/usr/bin/env bash
# SPOILER: install a zone with an origin-sensitive alias and a stale IPv6 address.
set -euo pipefail

mkdir -p /var/lib/knot /srv/lab-sites/manual /srv/lab-sites/events
cat > /etc/knot/knot.conf <<'CONF'
server:
  listen: 127.0.0.1@53
zone:
  - domain: lab.test
    file: /var/lib/knot/lab.test.zone
CONF
cat > /var/lib/knot/lab.test.zone <<'ZONE'
$ORIGIN lab.test.
$TTL 60
@ IN SOA ns.lab.test. hostmaster.lab.test. ( 2026122101 3600 600 86400 60 )
  IN NS ns.lab.test.
ns IN A 127.0.0.1
web IN A 127.0.0.1
web IN AAAA ::1
events IN A 127.0.0.1
events IN AAAA ::2
$ORIGIN sites.lab.test.
manual.lab.test. IN CNAME web
ZONE
chown -R knot:knot /var/lib/knot
cat > /etc/nginx/nginx.conf <<'CONF'
user www-data;
worker_processes 1;
pid /run/nginx.pid;
events { worker_connections 128; }
http {
    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log;
    server {
        listen 127.0.0.1:8753;
        listen [::1]:8753;
        server_name manual.lab.test;
        root /srv/lab-sites/manual;
    }
    server {
        listen 127.0.0.1:8753;
        listen [::1]:8753;
        server_name events.lab.test;
        root /srv/lab-sites/events;
    }
}
CONF
printf 'Manual site ready\n' > /srv/lab-sites/manual/index.html
printf 'Events site ready\n' > /srv/lab-sites/events/index.html
printf 'nameserver 127.0.0.1\noptions timeout:1 attempts:1\n' > /etc/resolv.conf
systemctl enable --now knot nginx
