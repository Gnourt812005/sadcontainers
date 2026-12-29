#!/usr/bin/env bash
# SPOILER: verify contents, path types, cross-tree inode isolation, and archive links.
set -euo pipefail
fail() { echo "$1"; exit 1; }
live=/srv/records/live
candidate=/srv/backup/candidate
archive=/srv/backup/archive

# Compare against the initial bytes independently of either tree or a mutable manifest.
check_file() {
  local file=$1 expected=$2
  [[ -f $file && ! -L $file ]] || fail "missing or non-regular file: $file"
  cmp -s -- "$file" <(printf '%s' "$expected") || fail "content changed: $file"
}
accounts=$'account,region\ncedar,north\n'
monthly=$'period,total\n2026-11,418\n'
settings=$'retention=90\n'
check_file "$live/accounts/current.csv" "$accounts"
check_file "$live/reports/monthly.csv" "$monthly"
check_file "$live/settings.conf" "$settings"
check_file "$candidate/exports/accounts-2026.csv" "$accounts"
check_file "$candidate/reports/summary.csv" "$monthly"
check_file "$candidate/settings.conf" "$settings"
check_file "$candidate/export-status.txt" $'export completed\n'
check_file "$archive/week1/accounts.csv" "$accounts"
check_file "$archive/week2/accounts.csv" "$accounts"
check_file "$archive/week1/summary.txt" $'prior period: 391\n'
check_file "$archive/week2/summary.txt" $'prior period: 391\n'

# Reject extra candidate entries as well as symlinks or other non-file objects.
[[ $(find "$candidate" -mindepth 1 ! -type d | wc -l) -eq 4 ]] || fail 'candidate contains unexpected entries'
[[ $(find "$live" -mindepth 1 ! -type d | wc -l) -eq 3 ]] || fail 'live dataset contains unexpected entries'
for c in "$candidate/exports/accounts-2026.csv" "$candidate/reports/summary.csv" "$candidate/settings.conf" "$candidate/export-status.txt"; do
  for l in "$live/accounts/current.csv" "$live/reports/monthly.csv" "$live/settings.conf"; do
    [[ ! $c -ef $l ]] || fail 'candidate still shares an inode with the live dataset'
  done
done
[[ $archive/week1/accounts.csv -ef $archive/week2/accounts.csv && $archive/week1/accounts.csv -ef $live/accounts/current.csv ]] || fail 'archive account link group changed'
[[ $archive/week1/summary.txt -ef $archive/week2/summary.txt ]] || fail 'archive summary link group changed'
echo 'candidate is isolated and all data and archive links are intact'
