#!/usr/bin/env bash
# SPOILER: derive records from the fixtures and repeat after changing content.
set -euo pipefail
export LC_ALL=C
list=/srv/manifest/files.list
root=/srv/manifest/files
script=/srv/manifest/manifest.sh
scratch=$(mktemp -d)
fixture="$root/reports/final.txt"
cp -p -- "$fixture" "$scratch/original"
cleanup() {
  cp -p -- "$scratch/original" "$fixture"
  rm -rf -- "$scratch"
}
trap cleanup EXIT
cd "$root"
verify() {
  : > "$scratch/records"
  while IFS= read -r path || [[ -n $path ]]; do
    [[ -f $path ]] || { echo 'a listed file is missing'; return 1; }
    bytes=$(wc -c < "$path")
    bytes=$((bytes))
    digest=$(sha256sum < "$path")
    digest=${digest%% *}
    printf '%s|%s|%s\n' "$path" "$bytes" "$digest" >> "$scratch/records"
  done < "$list"
  sort "$scratch/records" > "$scratch/expected"
  for shell in dash bash zsh; do
    if ! timeout 2 "$shell" "$script" "$list" > "$scratch/output" 2>/dev/null; then
      echo "generator failed under $shell"; return 1
    fi
    if ! cmp -s "$scratch/expected" "$scratch/output"; then
      echo "incorrect manifest under $shell"; return 1
    fi
  done
}
verify
# A fresh unpredictable value prevents an answer cached for the original files.
printf 'checker update: %s\n' "$(cat /proc/sys/kernel/random/uuid)" >> "$fixture"
verify
