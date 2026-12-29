#!/usr/bin/env bash
# SPOILER: rebuild, recreate and probe through the companion; inspect the actual image.
set -euo pipefail
: "${LAB_PROJECT:?Run through the lab runner}"
fail() { echo "$*"; exit 1; }
app="${LAB_PROJECT}_app_1"
client="${LAB_PROJECT}_client_1"
tmp=$(mktemp -d .release-check.XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT

# Recreating discards manual repairs made only in a running container.
podman-compose -p "$LAB_PROJECT" build app >"$tmp/build.log" 2>&1 || fail 'The release image does not build.'
podman-compose -p "$LAB_PROJECT" up -d --force-recreate --no-deps app >"$tmp/start.log" 2>&1 || fail 'The rebuilt release container cannot start.'
[[ $(podman inspect -f '{{.State.Running}}' "$app") == true ]] || fail 'The release container is not running.'
[[ $(podman inspect -f '{{len .Mounts}}' "$app") == 0 ]] || fail 'The runtime must work without mounted files.'
[[ $(podman inspect -f '{{.Path}}' "$app") == /usr/local/bin/release-httpd ]] || fail 'Run the supplied release executable.'

expected=$'Harbor release 2026.12\nChannel: stable'
answered=false
for _ in {1..8}; do
    if body=$(podman exec "$client" curl --noproxy '*' -fsS --connect-timeout 1 --max-time 1 http://app:8471/ 2>/dev/null) && [[ $body == "$expected" ]]; then
        answered=true
        break
    fi
    sleep 0.25
done
[[ $answered == true ]] || fail 'The companion client cannot retrieve the expected release page on port 8471.'

# Export a new, never-started container: a live container could hide image files.
image=$(podman inspect -f '{{.Image}}' "$app")
audit=$(podman create "$image") || fail 'Cannot inspect the runtime image.'
trap 'podman rm "$audit" >/dev/null 2>&1; rm -rf -- "$tmp"' EXIT
podman export "$audit" >"$tmp/rootfs.tar" || fail 'Cannot export the runtime image.'
# Empty FHS directories such as /usr/local/src belong to the Debian base.
# Inspect files and links, preserving evidence of compilers and populated trees.
tar -tf "$tmp/rootfs.tar" | sed -e '/\/$/d' -e 's#^\./##' >"$tmp/files"
# Debian runtime packages include documentation and example C sources. Those
# are not a toolchain or the application's build tree. Match executable paths
# separately, and inspect application locations for leftover build artifacts.
compiler_pattern='(^|/)(bin|sbin)/([^/]*-)?(gcc(-[0-9]+)?|cc|clang(-[0-9]+)?|cc1|cc1plus|g\+\+(-[0-9]+)?)(/|$)|(^|/)(lib|libexec)/gcc(/|$)'
build_pattern='^(build|src|workspace)(/|$)|^(app|opt|usr/local|srv|release)/(.*/)?(build|src|workspace)(/|$)|^(app|opt|usr/local|srv|release)/.*\.(c|o|a)$|^[^/]+\.(c|o|a)$'
if grep -E "$compiler_pattern|$build_pattern" "$tmp/files" >"$tmp/unwanted"; then
    offending=$(head -n 1 "$tmp/unwanted")
    fail "The runtime image still contains a compiler or build tree: $offending"
fi
tar -xOf "$tmp/rootfs.tar" usr/share/release/page.txt >"$tmp/page" 2>/dev/null || fail 'The runtime image lacks the release page.'
[[ $(cat "$tmp/page") == "$expected" ]] || fail 'The runtime image has an unexpected release page.'
echo 'The rebuilt service serves the release page and its runtime image is clean.'
