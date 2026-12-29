# split-csv: split a big CSV into size-limited parts

**Level:** Easy · **Time:** 15m · **Tags:** data-processing, csv

`/srv/exports/orders.csv` is too big for the importer. The importer takes parts of at most 8192 bytes each, and it needs every part to start with the header line.

**Task:** split `/srv/exports/orders.csv` into exactly seven files, `/srv/exports/parts/part-1.csv` to `part-7.csv`. Rules:
- every part starts with the same header line as `orders.csv`
- no part is larger than 8192 bytes
- every data row appears exactly once across the parts, in the original order
- leave `orders.csv` as it is

Check: `make lab-check NAME=split-csv` (from the repo root, on your host).
