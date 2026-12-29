# merge-csv-parts: join a folder of CSV parts into one file

**Level:** Easy · **Time:** 15m · **Tags:** data-processing, csv

The nightly export wrote today's sales as numbered parts in `/srv/ingest`. The report job reads one CSV file, so it needs all of today's sales in one place.

**Task:** write one file, `/srv/reports/sales-all.csv`, that holds every row from the parts. Rules:
- the header line appears once, at the top
- every data row from every part appears, parts in numeric order (part 1 first)
- the parts in `/srv/ingest` stay as they are

Check: `make lab-check NAME=merge-csv-parts` (from the repo root, on your host).
