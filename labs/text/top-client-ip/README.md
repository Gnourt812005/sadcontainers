# top-client-ip: who is hammering the web server?

**Level:** Easy · **Time:** 10m · **Tags:** linux-bash, bash

The web server's access log, `/var/log/webshop/access.log`, has grown too big to scroll through.
Someone suspects one client is causing most of the traffic.

**Task:** find the client IP address that made the most requests in that log.
Write only that IP address to `/home/learner/busiest-client.txt`.

Check: `make lab-check NAME=top-client-ip` (from the repo root, on your host).
