#!/usr/bin/env bash
# SPOILER: seeds an old compiled cache, then advances only the source release.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# A distinct RUN instruction reseeds this lab's cache even after an earlier run.
# The package-install layer remains reusable; nothing downloads in this script.
printf '3.1.0\n' > release.txt
seed=.seed.Containerfile
trap 'rm -f -- "$seed"' EXIT
sed -e '/^RUN --mount=type=cache,/i ARG LAB_CACHE_SEED' \
    -e 's/if \[ ! -x \/build-cache\/release-probe \]; then/if [ -n "$LAB_CACHE_SEED" ]; then/' \
    Containerfile > "$seed"
podman build --pull=never --build-arg "LAB_CACHE_SEED=$(date +%s%N)" \
    --target compiler -f "$seed" . >/dev/null
rm -f -- "$seed"
trap - EXIT

printf '3.2.1\n' > release.txt
podman-compose -p "$LAB_PROJECT" build app >/dev/null
podman-compose -p "$LAB_PROJECT" up -d --no-build --force-recreate >/dev/null
