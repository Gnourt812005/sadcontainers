#!/usr/bin/env bash
# SPOILER: require the original service and catalog and test from the companion.
set -u
app="${LAB_PROJECT}_app_1"
client="${LAB_PROJECT}_client_1"
server_hash=7466257ffb0f70303732309b6cd0fa51dd5d2351c273327f8064fa180519f178
message_hash=f12b18abc4446707f7c08fb0191bdfe7d5803f016b125e603597ba74f3dba2b4

for attempt in {1..18}; do
  if podman exec "$app" python3 -c 'import pathlib, sys; sys.exit(pathlib.Path("/proc/1/cmdline").read_bytes().split(b"\0")[:2] != [b"python3", b"/srv/server.py"])' >/dev/null 2>&1 &&
     [[ $(podman exec "$app" sha256sum /srv/server.py 2>/dev/null | cut -d ' ' -f 1) == "$server_hash" ]] &&
     [[ $(podman exec "$app" sha256sum /srv/catalog.txt 2>/dev/null | cut -d ' ' -f 1) == "$message_hash" ]] &&
     [[ $(podman exec "$client" sha256sum /srv/manifest.txt 2>/dev/null | cut -d ' ' -f 1) == "$message_hash" ]] &&
     podman exec "$client" python3 -c 'from pathlib import Path; from urllib.request import build_opener, ProxyHandler; import sys; body = build_opener(ProxyHandler({})).open("http://app:8731/message", timeout=1).read(); sys.exit(body != Path("/srv/manifest.txt").read_bytes())' >/dev/null 2>&1; then
    exit 0
  fi
  sleep 0.5
done
echo 'the original service and catalog must deliver the manifest message to the client'
exit 1
