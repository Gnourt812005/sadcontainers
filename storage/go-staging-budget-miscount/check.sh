#!/usr/bin/env bash
# SPOILER: verify the service export, retained data, staging location and budget behavior.
set -euo pipefail
fail() { echo "$1"; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/expected" <<'SUM'
b4b76eea3be90f9c8fd1be40b57c8369a44586071049a3cb7f3a4e993d10a751  customers.txt
658dcff35e2a5067514998b5ef500d8ed3bf187e2c09a2c300c8a44eaa316196  orders.txt
SUM
cmp -s "$tmp/expected" /srv/exporter/manifest.sha256 || fail 'the manifest has changed'
(cd /srv/exporter/input && sha256sum -c "$tmp/expected" >/dev/null) || fail 'retained inputs changed'
[[ $(find /srv/exporter/input -mindepth 1 -maxdepth 1 | wc -l) == 2 ]] || fail 'unexpected files in the input directory'
# The environment file is configuration, so do not execute it as a shell script.
[[ $(sed -n 's/^STAGING_BUDGET=//p' /etc/exporter/worker.env) == 300000 ]] || fail 'the staging budget changed'
stage=$(sed -n 's/^STAGING_DIR=//p' /etc/exporter/worker.env)
[[ -n $stage ]] || fail 'staging directory is missing'
stage=$(realpath -m "$stage")
input=$(realpath /srv/exporter/input)
[[ $stage != "$input" && $stage != "$input/"* ]] || fail 'temporary output is still inside the inputs'
rm -f /srv/exports/release.tar
systemctl restart export-worker.service >/dev/null 2>&1 || fail 'the export service failed'
[[ -f /srv/exports/release.tar ]] || fail 'the archive was not created'
tar -tf /srv/exports/release.tar > "$tmp/list" || fail 'the archive cannot be read'
printf 'customers.txt\norders.txt\n' > "$tmp/names"
sort "$tmp/list" > "$tmp/sorted"
cmp -s "$tmp/names" "$tmp/sorted" || fail 'the archive has unexpected entries'
mkdir "$tmp/unpacked"
tar -xf /srv/exports/release.tar -C "$tmp/unpacked" || fail 'the archive cannot be unpacked'
(cd "$tmp/unpacked" && sha256sum -c "$tmp/expected" >/dev/null) || fail 'the archive does not match the manifest'
(cd /srv/exporter/input && sha256sum -c "$tmp/expected" >/dev/null) || fail 'the export changed retained inputs'
# A different oversized input must be rejected, even if the normal export succeeds.
mkdir "$tmp/input" "$tmp/stage"
printf 'independent probe\n' > "$tmp/input/probe.txt"
INPUT_DIR="$tmp/input" STAGING_DIR="$tmp/stage" OUTPUT_FILE="$tmp/probe.tar" STAGING_BUDGET=300000 /usr/local/libexec/export-worker >/dev/null 2>&1 || fail 'the worker cannot export a different input'
[[ $(tar -xOf "$tmp/probe.tar" probe.txt) == 'independent probe' ]] || fail 'the worker did not export the probe input'
head -c 310000 /dev/zero > "$tmp/input/large.bin"
if INPUT_DIR="$tmp/input" STAGING_DIR="$tmp/stage" OUTPUT_FILE="$tmp/large.tar" STAGING_BUDGET=300000 /usr/local/libexec/export-worker >/dev/null 2>&1; then
    fail 'the worker accepted an export over budget'
fi
[[ ! -e $tmp/large.tar ]] || fail 'an over-budget archive was created'
echo 'export and budget checks passed'
