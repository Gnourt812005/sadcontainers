# apache-directoryindex-redirect-shadow: a migrated documentation site

**Level:** Medium · **Time:** 25m · **Tags:** web-servers, apache

The documentation site on port 8937 rejects requests for its root page. Its old health shortcut also sends visitors to an unrelated destination.

**Task:** Restore the root page from the deployed release and make `/previous-health` redirect to `/service-health/`, which should serve the health page. Preserve the other legacy redirects. The release manifest is at `/var/lib/docs-release/manifest.sha256`.

Check: `make lab-check NAME=apache-directoryindex-redirect-shadow` (from the repo root, on your host).
