# pg-count-cast-index-gap: slow shipment counts

**Level:** Medium · **Time:** 30m · **Tags:** databases, linux-bash, postgres, systemd

The shipment dashboard times out when it counts shipments for individual tenants. The local API listens on port 8471; its service is `shipment-api` and its application files are under `/opt/shipment-api`.

**Task:** restore fast, correct counts for individual tenants and shipment states. Each lookup must finish within 700 ms after the service restarts. Keep all shipment records unchanged.

For example: `curl 'http://127.0.0.1:8471/count?tenant=101&state=ready'`

Check: `make lab-check NAME=pg-count-cast-index-gap` (from the repo root, on your host).
