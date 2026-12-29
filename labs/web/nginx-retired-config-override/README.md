# nginx-retired-config-override: help site unavailable

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, nginx, systemd, web-servers

The local help site refuses connections on port 8491, although nginx is installed and enabled. The site files are under `/srv/helpdesk`.

**Task:** restore the help page at `http://127.0.0.1:8491/`. It must remain available after nginx restarts, and the nginx worker account must not be able to read the private sibling directory.

Check: `make lab-check NAME=nginx-retired-config-override` (from the repo root, on your host).
