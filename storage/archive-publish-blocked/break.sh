#!/usr/bin/env bash
# SPOILER: creates a bundle, a broken publisher, and the old site.
set -euo pipefail

groupadd site-publish
useradd --create-home --shell /bin/bash --gid site-publish publisher
mkdir -p /srv/releases /srv/www/archive-site /usr/local/bin
chown root:root /srv/www/archive-site
chmod 2775 /srv/www/archive-site
printf '%s\n' '<h1>Previous release</h1>' > /srv/www/archive-site/index.html
chown publisher:site-publish /srv/www/archive-site/index.html

# Keep the expected hashes in the bundle, alongside the files they describe.
python3 - <<'PY'
import hashlib, json, zipfile
assets = {
    'index.html': b'<!doctype html><title>Archive</title><h1>Release 42</h1>\n',
    'assets/site.css': b'body { color: #28465a; }\n',
}
manifest = {name: hashlib.sha256(data).hexdigest() for name, data in assets.items()}
with zipfile.ZipFile('/srv/releases/current.zip', 'w', zipfile.ZIP_DEFLATED) as bundle:
    for name, data in assets.items():
        bundle.writestr('public/' + name, data)
    bundle.writestr('manifest.json', json.dumps(manifest, sort_keys=True) + '\n')
    bundle.writestr('private/deploy.env', 'DEPLOY_CHANNEL=internal\n')
PY
chmod 644 /srv/releases/current.zip

cat > /usr/local/bin/publish-site <<'S'
#!/usr/bin/env bash
set -euo pipefail
bundle=/srv/releases/current.zip
destination=/srv/www/archive-site
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
unzip -q "$bundle" 'public/*' -d "$stage"
cp -R "$stage/public/." "$destination/"
S
chmod 755 /usr/local/bin/publish-site

rm -f /etc/nginx/sites-enabled/default
cat > /etc/nginx/sites-available/archive-site <<'S'
server {
    listen 8273;
    server_name _;
    root /srv/www/archive-site;
    location / { try_files $uri =404; }
}
S
ln -s /etc/nginx/sites-available/archive-site /etc/nginx/sites-enabled/archive-site
systemctl enable nginx
systemctl restart nginx
