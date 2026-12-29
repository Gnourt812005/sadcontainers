#!/usr/bin/env bash
# SPOILER: recover the publication source and deployed tree from the offline release.
set -euo pipefail

systemctl stop fieldnotes-publish.timer fieldnotes-publish.service
release=/opt/fieldnotes/releases/2026.12
(cd "$release/public" && sha256sum -c ../SHA256SUMS)
cp -a "$release/public/." /srv/fieldnotes/staging/
systemctl start fieldnotes-publish.service
apache2ctl configtest
systemctl restart apache2.service
systemctl enable --now fieldnotes-publish.timer
