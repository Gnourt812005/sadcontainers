#!/usr/bin/env bash
# SPOILER: verify the original digest, archive size, header and full row multiset.
set -euo pipefail
fail() { echo "$1"; exit 1; }
src=/srv/inventory/export.csv
archive=/srv/inventory/upload
sha256sum -c --status /var/lib/inventory-fixture/source.sha256 || fail 'source export has changed'
[[ -f $archive ]] || fail 'upload archive is missing'
(( $(stat -c %s "$archive") < 18 * 1024 )) || fail 'upload archive is not smaller than 18 KiB'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Detect formats by their decoders, not the filename; reject invalid streams.
if gzip -t -- "$archive" 2>/dev/null; then
  gzip -dc -- "$archive" > "$tmp/unpacked" || fail 'archive cannot be decompressed'
elif xz -t -- "$archive" 2>/dev/null; then
  xz -dc -- "$archive" > "$tmp/unpacked" || fail 'archive cannot be decompressed'
elif zstd -q -t -- "$archive" 2>/dev/null; then
  zstd -q -dc -- "$archive" > "$tmp/unpacked" || fail 'archive cannot be decompressed'
else
  fail 'upload is not a valid gzip, xz, or zstd archive'
fi
[[ $(head -n 1 "$src") == "$(head -n 1 "$tmp/unpacked")" ]] || fail 'header does not match'
# Sorting preserves multiplicity, unlike a set comparison.
LC_ALL=C tail -n +2 "$src" | LC_ALL=C sort > "$tmp/source-rows"
LC_ALL=C tail -n +2 "$tmp/unpacked" | LC_ALL=C sort > "$tmp/upload-rows"
cmp -s "$tmp/source-rows" "$tmp/upload-rows" || fail 'data rows differ from the export'
