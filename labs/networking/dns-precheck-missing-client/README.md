# dns-precheck-missing-client: dashboard startup fails

**Level:** Medium · **Time:** 25m · **Tags:** dns, linux-bash, systemd

The local dashboard fails its mandatory startup check and is unavailable on port 8641. A package bundle for this machine is available under `/opt/packages`.

**Task:** restore the dashboard and its DNS dependency. The dashboard's startup check must remain unchanged, and the services must still work after restarting them. All required resources are local.

Check: `make lab-check NAME=dns-precheck-missing-client` (from the repo root, on your host).
