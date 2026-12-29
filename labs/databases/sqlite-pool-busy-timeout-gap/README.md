# sqlite-pool-busy-timeout-gap: reservations under load

**Level:** Medium · **Time:** 35m · **Tags:** databases, golang, languages, sqlite

The reservation service on port 8539 intermittently rejects simultaneous requests. Reports also sometimes stall while reservations are being made. Its source is in `/opt/reservations`, and the service is managed by systemd as `reservations.service`.

**Task:** restore reliable concurrent reservations and reporting, preserving the existing reservation data. Your changes must survive a service restart.

Check: `make lab-check NAME=sqlite-pool-busy-timeout-gap` (from the repo root, on your host).
