#!/usr/bin/env bash
# SPOILER: use the available extractor and grant the publishing group access.
set -euo pipefail
chown root:site-publish /srv/www/archive-site
cat > /usr/local/bin/publish-site <<'S'
#!/usr/bin/env bash
set -euo pipefail
bundle=/srv/releases/current.zip
destination=/srv/www/archive-site
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
python3 -m zipfile -e "$bundle" "$stage"
cp -R "$stage/public/." "$destination/"
S
chmod 755 /usr/local/bin/publish-site
runuser -u publisher -- /usr/local/bin/publish-site
