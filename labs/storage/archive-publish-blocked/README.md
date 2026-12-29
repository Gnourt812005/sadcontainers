# archive-publish-blocked: a release that will not publish

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, python, nginx

The release bundle at /srv/releases/current.zip is ready, but publishing fails and the site on port 8273 still shows an older release. The machine has no network access for installing additional tools.

**Task:** restore publishing so /usr/local/bin/publish-site succeeds when run as publisher, and the site serves the release files described by the bundle's manifest. Keep private deployment metadata out of the document root at /srv/www/archive-site.

Check: make lab-check NAME=archive-publish-blocked (from labs/, on your host).
