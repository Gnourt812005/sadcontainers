# go-staging-budget-miscount: an export that exceeds its budget

**Level:** Medium · **Time:** 35m · **Tags:** linux-bash, golang, languages, systemd

The export worker refuses to create `/srv/exports/release.tar`, although the filesystem has plenty of free space. The expected archive contents are listed in `/srv/exporter/manifest.sha256`.

**Task:** restore the export service so it produces the matching archive after a restart. Keep the retained inputs unchanged and keep the configured staging budget at its current value. The worker must still enforce its budget for larger exports.

Check: `make lab-check NAME=go-staging-budget-miscount` (from the repo root, on your host).
