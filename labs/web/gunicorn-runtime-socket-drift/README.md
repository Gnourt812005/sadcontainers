# gunicorn-runtime-socket-drift: shipment API gateway errors

**Level:** Medium · **Time:** 25m · **Tags:** languages, linux-bash, web-servers, gunicorn, nginx, python, systemd

The shipment API's Gunicorn service appears healthy, but requests through nginx on port 8527 return gateway errors.

**Task:** restore the seeded shipment response through nginx. Both services must work after a restart, and the application source must remain unchanged.

Check: `make lab-check NAME=gunicorn-runtime-socket-drift` (from the repo root, on your host).
