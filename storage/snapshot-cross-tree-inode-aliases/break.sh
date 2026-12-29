#!/usr/bin/env bash
# SPOILER: populate the live dataset and backups with cross-tree aliases.
set -euo pipefail

mkdir -p /srv/records/live/{accounts,reports} /srv/backup/candidate/{exports,reports} /srv/backup/archive/{week1,week2}
printf 'account,region\ncedar,north\n' > /srv/records/live/accounts/current.csv
printf 'period,total\n2026-11,418\n' > /srv/records/live/reports/monthly.csv
printf 'retention=90\n' > /srv/records/live/settings.conf
# Export names differ from the source names; another entry resolves via symlink.
ln /srv/records/live/accounts/current.csv /srv/backup/candidate/exports/accounts-2026.csv
ln /srv/records/live/reports/monthly.csv /srv/backup/candidate/reports/summary.csv
ln -s /srv/records/live/settings.conf /srv/backup/candidate/settings.conf
printf 'export completed\n' > /srv/backup/candidate/export-status.txt
# Historical snapshots intentionally share inodes with each other and live data.
ln /srv/records/live/accounts/current.csv /srv/backup/archive/week1/accounts.csv
ln /srv/backup/archive/week1/accounts.csv /srv/backup/archive/week2/accounts.csv
printf 'prior period: 391\n' > /srv/backup/archive/week1/summary.txt
ln /srv/backup/archive/week1/summary.txt /srv/backup/archive/week2/summary.txt
