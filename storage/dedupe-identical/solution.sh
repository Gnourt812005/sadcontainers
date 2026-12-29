#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Hash every file, then for each group of identical files keep the first path and
# replace the others with hard links to it. A hard link is another name for the same
# inode, so the path and its bytes stay the same and the data is stored once.
# cmp guards against a hash collision before anything is replaced.
root=/srv/photos
prev="" keep=""
find "$root" -type f -print0 | xargs -0 sha256sum | sort | while read -r hash path; do
  if [[ $hash == "$prev" ]] && cmp -s "$keep" "$path"; then
    ln -f "$keep" "$path"
  else
    prev=$hash keep=$path
  fi
done
