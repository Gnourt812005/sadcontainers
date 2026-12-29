#!/usr/bin/env bash
# SPOILER: builds the search task. Runs as root inside the lab via stdin.
set -euo pipefail

# A fresh random word on every boot, so the answer can't be memorised or guessed.
# 512 random bytes filtered to a 33-char set leaves ~66 chars, so cut -c1-16 always
# gets 16. Reading a finite head -c keeps tr from being killed by SIGPIPE.
secret=$(head -c 512 /dev/urandom | tr -dc 'a-km-z2-9' | cut -c1-16)
[[ ${#secret} -eq 16 ]] || { echo "could not generate a secret" >&2; exit 1; }

# The checker only needs a hash, so the plain word is never written to the lab's disk.
install -d -m 0700 /var/lib/lab-buried-secret
printf '%s\n' "$secret" | md5sum | cut -d' ' -f1 > /var/lib/lab-buried-secret/expected.md5
chmod 0600 /var/lib/lab-buried-secret/expected.md5

root=/srv/ops-config
mkdir -p "$root"

# Ordinary service configs: noise, so grep has to do real work.
for s in auth billing cache mail search web; do
  d=$root/services/$s
  mkdir -p "$d"
  cat > "$d/$s.conf" <<CONF
# $s settings, managed by ops
listen_port=$((20000 + RANDOM % 2000))
log_level=info
retries=$((RANDOM % 5 + 1))
CONF
  printf 'REGION=eu-west-%d\nTIMEOUT_MS=%d\n' $((RANDOM % 3 + 1)) $((RANDOM % 9000 + 500)) > "$d/$s.env"
done

# Archive noise: plenty of files, none with the marker.
mkdir -p "$root/archive"
for i in $(seq 1 30); do
  printf 'snapshot=%d\nowner=ops\nchecksum=%08x\n' "$i" "$RANDOM$RANDOM" > "$root/archive/snap-$i.conf"
done

# Decoys: the same marker, but the value is empty or a placeholder. Real configs
# get these from copy-paste, so they look plausible at a glance.
printf 'ops-handoff:\n' >> "$root/services/web/web.conf"
printf 'ops-handoff: REPLACE_ME\n' >> "$root/services/auth/auth.env"
printf 'ops-handoff: changeme\n' >> "$root/services/mail/mail.conf"
mkdir -p "$root/templates"
printf '# template: copy and fill in\nops-handoff: <value-here>\n' > "$root/templates/service.conf.example"

# The real one: no file extension, sitting in a nested worker directory.
mkdir -p "$root/services/billing/worker"
cat > "$root/services/billing/worker/credentials" <<CRED
# worker credentials, rotated by ops
db_host=10.0.4.12
db_user=billing_worker
ops-handoff: $secret
CRED

chmod -R go+rX "$root"

# The note the learner starts from. It must look like a real handoff, not a puzzle.
install -d -o learner -g learner /home/learner
cat > /home/learner/handoff-note.txt <<'NOTE'
Priya,

Before I moved to the billing rota I took the worker's service password out of
the app config and parked it in the ops config tree on this box. It sits on a
line tagged "ops-handoff:" in one of the files there.

Put just the word after the tag into /home/learner/answer.txt and I'll rotate it
on Monday.

- Dan
NOTE
chown learner:learner /home/learner/handoff-note.txt
