# s3-keydate-retention-pagination: archive retention

**Level:** Medium · **Time:** 45m · **Tags:** aws-cli, finops, data-processing

The `records` object archive needs its retention policy applied. Use the inventory container's AWS CLI with endpoint `http://archive:9000`; for example, enter it with `podman exec -it ${LAB_PROJECT}_inventory_1 bash`.

**Task:** For objects under `exports/YYYY/MM/DD/` with valid dates, delete those dated before 2021-04-01. Move those dated from 2021-04-01 up to (but excluding) 2024-04-01 to GLACIER. Leave newer objects and keys outside that pattern in STANDARD. Preserve the content and metadata of every retained object.

Check: `make lab-check NAME=s3-keydate-retention-pagination` (from the repo root, on your host).
