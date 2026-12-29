#!/usr/bin/env bash
# SPOILER: require a fresh publish and compare files and HTTP with the bundle.
set -uo pipefail
fail() { echo "$1"; exit 1; }
root=/srv/www/archive-site
[[ ! -e $root/private && ! -e $root/deploy.env && ! -e $root/manifest.json ]] || fail 'private bundle contents are in the document root'
# Remove the known release files so a no-op publisher cannot pass with stale output.
rm -f "$root/index.html" "$root/assets/site.css" || fail 'cannot prepare the publish check'
runuser -u publisher -- /usr/local/bin/publish-site >/dev/null 2>&1 || fail 'publishing as publisher failed'
for attempt in {1..18}; do
  if python3 - <<'PY'
import hashlib, json, pathlib, sys, urllib.request, zipfile
root = pathlib.Path('/srv/www/archive-site')
try:
    with zipfile.ZipFile('/srv/releases/current.zip') as bundle:
        manifest = json.loads(bundle.read('manifest.json'))
        for name, digest in manifest.items():
            original = bundle.read('public/' + name)
            local = (root / name).read_bytes()
            with urllib.request.urlopen('http://127.0.0.1:8273/' + name, timeout=1) as response:
                served = response.read()
            if any(hashlib.sha256(data).hexdigest() != digest for data in (original, local, served)):
                sys.exit(1)
        for name in bundle.namelist():
            if name.startswith('private/') and not name.endswith('/'):
                if (root / name).exists() or (root / pathlib.PurePosixPath(name).name).exists():
                    sys.exit(1)
except (OSError, ValueError, KeyError):
    sys.exit(1)
PY
  then exit 0; fi
  sleep 0.5
done
fail 'release files, HTTP responses, or private metadata are incorrect'
