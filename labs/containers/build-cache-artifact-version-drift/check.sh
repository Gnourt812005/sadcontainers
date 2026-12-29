#!/usr/bin/env bash
# SPOILER: inspect image contents, exercise changed inputs and warm caches, and check the real proxy.
set -euo pipefail
fail() { echo "$*"; exit 1; }
[[ -n ${LAB_PROJECT:-} ]] || fail 'the Compose project is not set'
[[ -f release.txt && $(cat release.txt) == 3.2.1 ]] || fail 'the source manifest must declare 3.2.1'
[[ -f src/release-probe.c && -f deps/banner.h ]] || fail 'local application sources are missing'

image_versions() {
    podman run --rm --network none --label io.github.platform-engineer.labs=1 \
        --entrypoint /bin/bash release-probe:candidate -ec \
        'cat /opt/release-probe/release.txt; /usr/local/bin/release-probe --version' 2>/dev/null
}
expected=$'3.2.1\n3.2.1'
[[ $(image_versions) == "$expected" ]] || fail 'the candidate image manifest and executable must both report 3.2.1'

# Restore the learner's source even when a build or an assertion fails.
original=$(cat release.txt)
log=.release-check.log
trap 'printf "%s\n" "$original" > release.txt; rm -f -- "$log"' EXIT
build_candidate() {
    if ! podman build --pull=never --target application -t release-probe:candidate . >"$log" 2>&1; then
        fail 'rebuilding the application image failed; check its build configuration'
    fi
}

# An unpredictable probe release rejects hardcoded version strings and a fix
# that merely deletes today's cached binary. Restore 3.2.1 with the cache warm.
probe="3.2.$((10000 + RANDOM))"
printf '%s\n' "$probe" > release.txt
build_candidate
[[ $(image_versions) == "$probe"$'\n'"$probe" ]] || fail 'a changed source manifest does not reach both image outputs'
printf '%s\n' "$original" > release.txt
build_candidate
[[ $(image_versions) == "$expected" ]] || fail 'the warm-cache rebuild does not produce matching 3.2.1 outputs'

# Recreate both services to reject edits made only in a running container.
podman-compose -p "$LAB_PROJECT" up -d --no-build --force-recreate >"$log" 2>&1 \
    || fail 'the application and proxy could not be recreated'
# The runner specifies these names. Avoid Compose's version-dependent ps flags;
# an unsupported flag must not silently terminate this check under set -e.
app="${LAB_PROJECT}_app_1"
proxy="${LAB_PROJECT}_proxy_1"
[[ $(podman inspect --format '{{.State.Running}}' "$app" 2>/dev/null) == true ]] \
    || fail 'the Compose application service is missing or stopped'
[[ $(podman inspect --format '{{.State.Running}}' "$proxy" 2>/dev/null) == true ]] \
    || fail 'the Compose proxy service is missing or stopped'
candidate=$(podman image inspect --format '{{.Id}}' release-probe:candidate) \
    || fail 'the candidate image could not be inspected'
[[ $(podman inspect --format '{{.Image}}' "$app") == "$candidate" ]] \
    || fail 'the application is not running the candidate image'
[[ $(podman exec "$app" /usr/local/bin/release-probe --version) == 3.2.1 ]] \
    || fail 'the running application executable does not report 3.2.1'
[[ $(podman exec "$app" curl -fsS --max-time 1 http://127.0.0.1:8080/) == 'release-probe 3.2.1' ]] \
    || fail 'the application itself does not serve 3.2.1'

for attempt in {1..12}; do
    answer=$(curl -fsS --max-time 0.5 http://127.0.0.1:8861/ 2>/dev/null) || answer=
    [[ $answer == 'release-probe 3.2.1' ]] && exit 0
    sleep 0.25
done
fail 'the proxy on port 8861 does not serve release-probe 3.2.1'
