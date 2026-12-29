#!/usr/bin/env bash
# SPOILER: the reference answer. Runs as root inside the lab via stdin.
awk '{ sub(/^[ \t]+/, ""); print $1 }' /var/log/webshop/access.log \
  | sort | uniq -c | sort -rn | head -n 1 | awk '{ print $2 }' > /home/learner/busiest-client.txt
chown learner:learner /home/learner/busiest-client.txt
