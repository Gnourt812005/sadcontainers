#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Creates its own old and new files, so deleting files by hand doesn't pass:
# the unit itself has to remove the old one.
dir=/srv/reports/outbox
[[ -f $dir/report-new-1.csv ]] || { echo "a fresh report in the outbox was deleted"; exit 1; }

old=$dir/check-old.csv new=$dir/check-new.csv
echo "id,total" > "$old"; touch -d '30 days ago' "$old"
echo "id,total" > "$new"

if ! out=$(systemctl start prune-outbox.service 2>&1); then
  echo "prune-outbox.service failed: $out"; exit 1
fi
[[ ! -e $old ]] || { echo "files older than 10 days are still in the outbox"; exit 1; }
[[ -e $new ]] || { echo "a fresh file was deleted"; exit 1; }
