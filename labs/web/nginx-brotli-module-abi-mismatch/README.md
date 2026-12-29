# nginx-brotli-module-abi-mismatch: a report without compression

**Level:** Medium · **Time:** 30m · **Tags:** web-servers, nginx

The reporting site on port 8426 serves its JSON report without compression. A recent nginx reload was rejected. The report is `/report.json`, and its expected contents are in `/srv/reports/report.json`.

**Task:** restore the site so it survives an nginx restart and serves the report with Brotli, gzip, or no compression as requested by the client. The decoded report must remain unchanged.

Check: `make lab-check NAME=nginx-brotli-module-abi-mismatch` (from the repo root, on your host).
