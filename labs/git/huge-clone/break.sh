#!/usr/bin/env bash
# SPOILER: seed shared handbook history with a renamed, retired export.
set -euo pipefail
origin=/srv/git/handbook.git
repo=$(mktemp -d /tmp/handbook-seed.XXXXXX)
as_learner() { runuser -u learner -- "$@" </dev/null; }
git_repo() { as_learner git -C "$repo" "$@"; }
commit() {
  chown -R learner:learner "$repo"
  git_repo -c core.compression=0 add .
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git_repo commit -m "$2" >/dev/null
}

# Build the team's history before giving Sam a clone.
mkdir -p /srv/git /home/learner
chown learner:learner /srv/git /home/learner "$repo"
as_learner git init --bare --initial-branch=main "$origin" >/dev/null
as_learner git clone "$origin" "$repo" >/dev/null 2>&1
export GIT_AUTHOR_NAME='Elena Cruz' GIT_AUTHOR_EMAIL='elena@example.test'
export GIT_COMMITTER_NAME='Elena Cruz' GIT_COMMITTER_EMAIL='elena@example.test'
cat > "$repo/README.md" <<'S'
# Shift handbook

Run `./handoff.sh SHIFT` to print the desk handoff checklist.
Brand artwork lives in images/logo.png.
S
commit '2026-04-01T09:00:00+0000' 'Introduce the shift handbook'
cat > "$repo/desk.conf" <<'S'
# Shift routing
team=operations
region=west

# Handoff contacts
primary=dispatch
backup=service-desk

# Review schedule
review=weekly
retention_days=14
format=text
S
commit '2026-04-02T09:00:00+0000' 'Define desk handoff settings'
cat > "$repo/handoff.sh" <<'S'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
. ./desk.conf
shift=${1:-}
if [[ -z $shift ]]; then
  echo 'Provide the shift name.' >&2
  exit 1
fi
printf 'Shift: %s\n' "$shift"
printf 'Team: %s (%s)\n' "$team" "$region"
printf 'Contact: %s; backup: %s\n' "$primary" "$backup"
printf 'Review: %s\n' "$review"
printf 'Keep notes for %s days in %s format.\n' "$retention_days" "$format"
S
chmod +x "$repo/handoff.sh"
commit '2026-04-03T09:00:00+0000' 'Print the handoff checklist'

# A valid uncompressed PNG keeps real artwork separate from the retired export.
mkdir -p "$repo/images" "$repo/exports"
perl > "$repo/images/logo.png" <<'P'
use strict;
use warnings;
sub chunk {
    my ($type, $data) = @_;
    my $crc = 0xffffffff;
    for my $byte (unpack('C*', $type . $data)) {
        $crc ^= $byte;
        for (1..8) { $crc = ($crc >> 1) ^ (0xedb88320 & -($crc & 1)); }
    }
    return pack('N', length($data)) . $type . $data . pack('N', $crc ^ 0xffffffff);
}
my $pixels = join('', map { "\0" . (pack('C3', 28, $_ % 256, 112) x 320) } 0..319);
my ($a, $b) = (1, 0);
for (unpack('C*', $pixels)) { $a = ($a + $_) % 65521; $b = ($b + $a) % 65521; }
my $z = "\x78\x01";
while (length($pixels)) {
    my $block = substr($pixels, 0, 65535, '');
    $z .= pack('Cvv', length($pixels) ? 0 : 1, length($block), 65535 - length($block)) . $block;
}
$z .= pack('N', ($b << 16) | $a);
print "\x89PNG\r\n\x1a\n", chunk('IHDR', pack('NNCCCCC', 320, 320, 8, 2, 0, 0, 0)),
    chunk('IDAT', $z), chunk('IEND', '');
P

# A fixed pseudo-random byte stream packs poorly and is quick to generate offline.
perl -e 'srand 20260404; for (1..7680) { print pack("L<*", map { int(rand(4294967296)) } 1..1024); }' > "$repo/exports/desk-dump.bin"
echo 'The desk artwork is approved for shift notices.' >> "$repo/README.md"
export GIT_AUTHOR_NAME='Jonah Reed' GIT_AUTHOR_EMAIL='jonah@example.test'
export GIT_COMMITTER_NAME='Jonah Reed' GIT_COMMITTER_EMAIL='jonah@example.test'
commit '2026-04-04T09:00:00+0000' 'Archive desk export and approve artwork'
as_learner mkdir -p "$repo/archive"
git_repo mv exports/desk-dump.bin archive/desk-export.bin
rmdir "$repo/exports"
sed -i 's/review=weekly/review=daily/' "$repo/desk.conf"
commit '2026-04-05T09:00:00+0000' 'Organize archives and review handoffs daily'
git_repo rm archive/desk-export.bin >/dev/null
echo 'Desk exports are retained by the records service.' >> "$repo/README.md"
commit '2026-04-06T09:00:00+0000' 'Retire desk exports and document records ownership'
git_repo tag v1.0

# Both maintained lines retain the export in their ancestry, even though tips are small.
git_repo switch -c release/1.x >/dev/null
sed -i 's/backup=service-desk/backup=legacy-desk/' "$repo/desk.conf"
commit '2026-04-07T09:00:00+0000' 'Route legacy shift escalations'
git_repo tag v1.1
git_repo switch main >/dev/null
sed -i 's/retention_days=14/retention_days=21/' "$repo/desk.conf"
commit '2026-04-08T09:00:00+0000' 'Keep current shift notes for three weeks'
git_repo -c pack.compression=0 push origin main release/1.x --tags >/dev/null 2>&1
rm -rf "$repo"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
as_learner git clone "$origin" /home/learner/handbook >/dev/null 2>&1
