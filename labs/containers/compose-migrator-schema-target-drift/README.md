# compose-migrator-schema-target-drift: booking API cannot finish requests

**Level:** Hard · **Time:** 45m · **Tags:** databases, docker, golang, languages, postgres, nginx, podman, ssl

A small booking API sits behind HTTPS at `https://127.0.0.1:9571/`. Since the last deployment, requests to it do not complete. The database holds three seeded bookings that must not be lost.

Trust anchor for clients: `certs/root.pem` (in your working directory).

**Task:** make the service work end to end. A booking created through `https://127.0.0.1:9571/bookings` (JSON body with `guest`, `slot` and optional `party_size`) must be readable again from `/bookings/<id>`. The stack must also keep working when it is stopped and started again with `podman-compose -p lab-compose-migrator-schema-target-drift ...`. Do not use `podman-compose down -v`.

Check: `make lab-check NAME=compose-migrator-schema-target-drift` (from the repo root, on your host).
