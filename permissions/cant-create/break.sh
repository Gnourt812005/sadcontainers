#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# Layer 1: a system-wide profile snippet, sourced by every login shell.
# Twist: umask 0377 makes new directories unenterable (mode 0400) and new files read-only.
cat > /etc/profile.d/hardening.sh <<'S'
# Tighten default permissions for new files.
umask 0377
S
chmod 644 /etc/profile.d/hardening.sh

# Layer 2: the same mistake repeated at the end of the learner's ~/.profile.
# Not in ~/.bashrc: Debian's .bashrc returns early in non-interactive shells, so a
# login shell run by a script would skip it. ~/.profile is read by every login shell.
cat >> /home/learner/.profile <<'S'

# Keep new files private.
umask 0377
S
chown learner:learner /home/learner/.profile
