# compression-header-record-order: fit an inventory export

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, linux-other

The inventory export at `/srv/inventory/export.csv` exceeds the transfer service's compressed upload allowance.

**Task:** create `/srv/inventory/upload` as a gzip, xz, or zstd archive smaller than 18 KiB. It must decompress to the same header followed by exactly the same data lines, including duplicates. You may reorder the data lines, but keep the header first and leave the source unchanged.

Check: `make lab-check NAME=compression-header-record-order` (from the repo root, on your host).
