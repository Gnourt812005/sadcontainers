#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Both places must change: fixing only the system-wide file leaves the learner's
# ~/.profile, which every login shell reads after /etc/profile.d/.
sed -i 's/^umask 0377$/umask 022/' /etc/profile.d/hardening.sh /home/learner/.profile
