#!/usr/bin/env bash
# SPOILER: install an idempotent importer that treats manifest fields literally.
set -euo pipefail
cat > /usr/local/sbin/import-staff <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
while IFS=$'\t' read -r user group password; do
  if ! getent passwd "$user" >/dev/null; then
    useradd -m -s /bin/bash "$user"
  fi
  usermod -aG "$group" "$user"
  printf '%s:%s\n' "$user" "$password" | chpasswd
done < "$1"
SCRIPT
chmod 755 /usr/local/sbin/import-staff
/usr/local/sbin/import-staff /srv/onboarding/accounts.tsv
