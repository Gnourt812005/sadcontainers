# php-upstream-proxy-detour: dashboard data unavailable

**Level:** Medium · **Time:** 25m · **Tags:** languages, web-servers, apache, php, systemd

The inventory dashboard at `http://127.0.0.1:8896/` loads its layout, but its inventory totals are unavailable. The local inventory service is expected to be running.

**Task:** restore the dashboard's inventory totals. Keep the Apache configuration and dashboard application source unchanged; the result must survive service restarts.

Check: `make lab-check NAME=php-upstream-proxy-detour` (from the repo root, on your host).
