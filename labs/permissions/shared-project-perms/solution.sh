#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
d=/srv/team-atlas

# setgid: new files inherit the folder's group (atlas) instead of the creator's.
# sticky: only a file's owner may delete or rename it, even in a group-writable folder.
chmod g+s,+t "$d"

# The directory bits are not enough: tomas's umask 077 makes his new files 0600,
# so the team cannot write them. Use 002 like the other members.
sed -i 's/^umask 077$/umask 002/' /home/tomas/.profile
