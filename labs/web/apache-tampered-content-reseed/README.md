# apache-tampered-content-reseed: documentation that will not stay restored

**Level:** Hard · **Time:** 40m · **Tags:** hacking, apache, linux-bash, systemd, web-servers

The local documentation site at `http://127.0.0.1:9173/` unexpectedly redirects visitors.
Restoring pages has only helped briefly: the published content changes again.
The deployment is under `/srv/fieldnotes`, and the approved offline release and
SHA-256 manifest are under `/opt/fieldnotes/releases/2026.12/`.

**Task:** recover every public page and asset to the approved release. Keep the
recurring publication process operational and the site's private files inaccessible
over HTTP. The content must remain correct across three publication intervals and
Apache restarts. All incident fixtures are harmless and recovery needs no network.

Check: `make lab-check NAME=apache-tampered-content-reseed` (from the repo root, on your host).
