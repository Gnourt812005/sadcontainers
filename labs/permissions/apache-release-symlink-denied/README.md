# apache-release-symlink-denied: a release page is unavailable

**Level:** Medium · **Time:** 20m · **Tags:** web-servers, apache, linux-bash

Apache accepts connections on port 8647, but the deployed landing page and its stylesheet cannot be retrieved. The release manifest is at `/srv/harbor/manifest.sha256`.

**Task:** restore the site so its page and stylesheet match the manifest, including after Apache restarts. Keep private deployment files inaccessible and leave Apache configuration unchanged.

Check: `make lab-check NAME=apache-release-symlink-denied` (from the repo root, on your host).
