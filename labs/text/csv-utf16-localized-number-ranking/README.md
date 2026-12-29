# csv-utf16-localized-number-ranking: warehouse audit ranking

**Level:** Medium · **Time:** 25m · **Tags:** data-processing, csv, sql

The warehouse audit export is at `/srv/audit/sites.csv`, with import instructions at `/srv/audit/import.txt`. The audit team needs the site with the highest discrepancy count among sites whose capacity is below 48,000 units.

**Task:** Put that site's original label in `/srv/audit/selected-site.txt` as UTF-8 followed by one newline. Keep the source export unchanged.

Check: `make lab-check NAME=csv-utf16-localized-number-ranking` (from the repo root, on your host).
