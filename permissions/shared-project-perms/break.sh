#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# One shared group for the team; each member also gets a private primary group
# (useradd -U), like on a stock Debian server.
getent group atlas >/dev/null || groupadd atlas
for u in mara tomas ines; do
  id "$u" >/dev/null 2>&1 || useradd -m -U -G atlas "$u"
done

# The team convention for group-writable files (umask 002) on the two members who
# follow it. The stock default here is 022, which leaves new files read-only to the group.
for u in mara ines; do
  printf 'umask 002\n' >> "/home/$u/.profile"
  chown "$u:$u" "/home/$u/.profile"
done

# Twist: tomas's login profile sets a strict umask. Fixing the directory bits
# alone still leaves tomas's new files unreadable and unwritable to the team.
cat >> /home/tomas/.profile <<'P'
# Keep my working files to myself.
umask 077
P
chown tomas:tomas /home/tomas/.profile

# The shared folder looks fine at first glance: right owner, right group, 775.
# What it lacks is the setgid bit (new files take the creator's own group) and
# the sticky bit (members can delete each other's files).
d=/srv/team-atlas
mkdir -p "$d"
chown root:atlas "$d"
chmod 775 "$d"
echo "kickoff notes, please add yours" > "$d/kickoff.txt"
chown mara:mara "$d/kickoff.txt"
