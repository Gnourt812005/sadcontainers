# csv-multiline-byte-partition: prepare an export for upload

**Level:** Medium · **Time:** 30m · **Tags:** data-processing, csv, python

The export at `/opt/dispatch/export.csv` needs to be uploaded in six similarly sized files. Each upload has a 24 KiB limit, and every record must arrive intact and in its original order.

**Task:** Create `~/upload-parts/part-01.csv` through `part-06.csv`. Each file must include the original header and at least one record. The difference in byte size between the largest and smallest files must be no greater than the size of the largest serialized input record.

Check: `make lab-check NAME=csv-multiline-byte-partition` (from the repo root, on your host).
