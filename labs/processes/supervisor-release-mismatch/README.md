# supervisor-release-mismatch: dashboard gateway errors

**Level:** Medium · **Time:** 25m · **Tags:** languages, linux-bash, python, supervisord, nginx, web-servers

The local dashboard returns a gateway error over HTTPS even though its application is reported as running. The current release should identify itself as `dashboard-2026.12`.

**Task:** restore the dashboard on port 9447 so it continues to serve the current release after its services restart. Preserve the release files.

Check: `make lab-check NAME=supervisor-release-mismatch` (from the repo root, on your host).
