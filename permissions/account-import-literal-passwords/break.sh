#!/usr/bin/env bash
# SPOILER: seed an onboarding manifest and an existing staff account.
set -euo pipefail

mkdir -p /srv/onboarding /var/lib/onboarding
for group in staff-archive staff-ops staff-review staff-existing; do
  groupadd "$group"
done
useradd -m -s /bin/bash -G staff-existing marina
printf '%s\n' 'marina:OldOnboarding7' | chpasswd
printf '%s\n' 'Quarterly notes: retain this file.' > /home/marina/notes.txt
printf '%s\n' 'layout=compact' > /home/marina/.preferences
chown marina:marina /home/marina/notes.txt /home/marina/.preferences
sha256sum /home/marina/notes.txt /home/marina/.preferences > /var/lib/onboarding/home.sha256
cat > /srv/onboarding/accounts.tsv <<'MANIFEST'
marina	staff-ops	Harbor$Map!7
nolan	staff-review	Birch\Trail#8
sela	staff-archive	Cloud`Nine`&4
MANIFEST
chmod 644 /srv/onboarding/accounts.tsv
