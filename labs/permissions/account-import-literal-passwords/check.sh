#!/usr/bin/env bash
# SPOILER: verify authentication and memberships before and after a repeat import.
set -euo pipefail

fail() { echo "$1"; exit 1; }
manifest=/srv/onboarding/accounts.tsv
importer=/usr/local/sbin/import-staff
[[ -x $importer && -f $importer ]] || fail 'the import script is missing or not executable'
[[ -f $manifest ]] || fail 'the onboarding manifest is missing'
# The source records must remain intact, so removing a difficult row cannot pass.
cmp -s "$manifest" <(cat <<'MANIFEST'
marina	staff-ops	Harbor$Map!7
nolan	staff-review	Birch\Trail#8
sela	staff-archive	Cloud`Nine`&4
MANIFEST
) || fail 'the onboarding manifest has changed'

verify() {
  local user group password output
  while IFS=$'\t' read -r user group password; do
    id -nG "$user" 2>/dev/null | tr ' ' '\n' | grep -Fx -- "$group" >/dev/null || fail "required group missing for $user"
    # su runs as an unprivileged user so PAM must actually verify the password.
    output=$(printf '%s\n' "$password" | timeout 3s runuser -u learner -- su -s /bin/sh "$user" -c 'printf authenticated' 2>/dev/null) || fail "authentication failed for $user"
    [[ $output == authenticated ]] || fail "authentication failed for $user"
  done < "$manifest"
  id -nG marina | tr ' ' '\n' | grep -Fx staff-existing >/dev/null || fail 'an existing supplementary group was removed'
  sha256sum -c --status /var/lib/onboarding/home.sha256 || fail 'existing home files changed'
}

verify
# A successful rerun must leave the same observable state.
timeout 5s "$importer" "$manifest" >/dev/null 2>&1 || fail 'the second import failed'
verify
