#!/usr/bin/env bash
# SPOILER: normalize the catalog and declare its storage behavior.
set -euo pipefail
repo=/home/learner/pricelist
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }

# Limit normalization to the catalog so the Windows file remains intact.
tr -d '\r' < "$repo/catalog.csv" > "$repo/catalog.tmp"
mv "$repo/catalog.tmp" "$repo/catalog.csv"
printf 'catalog.csv text eol=lf\n' > "$repo/.gitattributes"
chown learner:learner "$repo/catalog.csv" "$repo/.gitattributes"
git_repo add .gitattributes catalog.csv
git_repo commit -m 'Normalize catalog line endings' >/dev/null
git_repo push origin feature/tax-rate >/dev/null 2>&1
