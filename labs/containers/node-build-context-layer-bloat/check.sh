#!/usr/bin/env bash
# SPOILER: enforce the image budget and probe the deployed image rather than a lookalike response.
set -euo pipefail
fail() { echo "$*"; exit 1; }
: "${LAB_PROJECT:?runner must supply the compose project}"
container="${LAB_PROJECT}_api_1"
image=$(podman image inspect parcel-api:lean --format '{{.Id}}' 2>/dev/null) \
  || fail 'parcel-api:lean is missing'
size=$(podman image inspect parcel-api:lean --format '{{.Size}}' 2>/dev/null) \
  || fail 'cannot inspect release image size'
[[ $size =~ ^[0-9]+$ ]] && (( size < 180 * 1024 * 1024 )) \
  || fail 'parcel-api:lean must be smaller than 180 MiB'
running=$(podman inspect "$container" --format '{{.Image}}' 2>/dev/null) \
  || fail 'the compose API container is missing'
[[ ${running#sha256:} == "${image#sha256:}" ]] \
  || fail 'the compose API is not using parcel-api:lean; recreate it'
[[ $(podman inspect "$container" --format '{{.State.Running}}') == true ]] \
  || fail 'the compose API is not running'
[[ $(podman inspect "$container" --format '{{len .Mounts}}') == 0 ]] \
  || fail 'the API must run from its image without mounted replacements'
[[ $(podman inspect "$container" --format '{{index .Config.Labels "io.github.platform-engineer.labs"}}') == 1 ]] \
  || fail 'the API container must retain its lab label'

# Probe from inside the container too: a different host listener cannot satisfy
# the check while the project's image serves a broken API. Node is available in
# both supplied images, so no curl package is needed in the slim runtime.
podman exec -i "$container" /usr/bin/node <<'JS' || fail 'the image-backed API failed its functional probes'
const http = require('node:http');
const cases = [
  ['/health', 200, {status:'ok'}],
  ['/lookup/PK-104', 200, {id:'PK-104',destination:'Da Nang',status:'sorted'}],
  ['/lookup/PK-218', 200, {id:'PK-218',destination:'Hue',status:'in-transit'}],
  ['/lookup/PK-309', 200, {id:'PK-309',destination:'Can Tho',status:'delivered'}],
  ['/lookup/PK-999', 404, {error:'not found'}]
];
const deadline = setTimeout(() => process.exit(1), 3500);
(async () => {
  for (const [path, status, expected] of cases) {
    const token = require('node:crypto').randomBytes(12).toString('hex');
    const probe = () => new Promise((resolve, reject) => {
      const req = http.get('http://127.0.0.1:8764' + path + '?challenge=' + token, res => {
        let body = '';
        res.on('data', chunk => { body += chunk; });
        res.on('end', () => {
          try {
            const actual = JSON.parse(body);
            if (res.statusCode !== status || res.headers['x-parcel-challenge'] !== token ||
                JSON.stringify(actual) !== JSON.stringify(expected)) throw Error('unexpected response');
            resolve();
          } catch (err) { reject(err); }
        });
      });
      req.on('error', reject);
      req.setTimeout(700, () => req.destroy(Error('request timeout')));
    });
    // Compose reports a started container before Node necessarily listens.
    for (let attempt = 0; ; attempt++) {
      try { await probe(); break; }
      catch (err) {
        if (attempt === 5) throw err;
        await new Promise(resolve => setTimeout(resolve, 100));
      }
    }
  }
  clearTimeout(deadline);
})().catch(() => process.exit(1));
JS

# Check the published port as well as the process inside the selected image.
for route in health lookup/PK-104 lookup/PK-218 lookup/PK-309; do
  case "$route" in
    health) expected='{"status":"ok"}' ;;
    lookup/PK-104) expected='{"id":"PK-104","destination":"Da Nang","status":"sorted"}' ;;
    lookup/PK-218) expected='{"id":"PK-218","destination":"Hue","status":"in-transit"}' ;;
    lookup/PK-309) expected='{"id":"PK-309","destination":"Can Tho","status":"delivered"}' ;;
  esac
  body=$(curl --noproxy '*' -fsS --max-time 0.7 "http://127.0.0.1:8764/$route") \
    || fail 'the published API on port 8764 is unavailable'
  [[ $body == "$expected" ]] || fail "port 8764 returned an unexpected response for $route"
done
echo 'release image is below budget and the compose API passes all probes'
