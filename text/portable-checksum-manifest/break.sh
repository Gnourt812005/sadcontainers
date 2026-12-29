#!/usr/bin/env bash
# SPOILER: install a shell-specific generator and tricky file names.
set -euo pipefail

mkdir -p '/srv/manifest/files/reports' '/srv/manifest/files/archive set'
printf 'north 17\n' > '/srv/manifest/files/reports/daily summary.txt'
printf 'west 42\n' > '/srv/manifest/files/archive set/back\up.txt'
printf 'final record\n' > '/srv/manifest/files/reports/final.txt'
printf '%s\n%s\n%s' 'reports/final.txt' 'archive set/back\up.txt' 'reports/daily summary.txt' > /srv/manifest/files.list
cat > /srv/manifest/manifest.sh <<'S'
#!/usr/bin/env bash
while read path; do
  bytes=$(stat -c %s $path)
  digest=$(sha256sum $path | cut -d ' ' -f 1)
  printf '%s|%s|%s\n' "$path" "$bytes" "$digest"
done < "$1" | sort
S
chown learner:learner /srv/manifest/manifest.sh
chmod 755 /srv/manifest/manifest.sh
