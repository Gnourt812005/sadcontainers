# sqlite-report-drift: inventory report does not match the manifest

**Level:** Medium · **Time:** 25m · **Tags:** data-processing, databases, languages, python, sql, sqlite

The inventory report omits an item that is in stock and lists another item under the wrong warehouse. The supplied import manifest contains the intended values.

**Task:** repair the inventory data so the unchanged report shows the intended item-to-warehouse mapping and quantities. Keep unrelated records unchanged and preserve foreign-key integrity.

Check: `make lab-check NAME=sqlite-report-drift` (from the repo root, on your host).
