#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Only the real line matches: a full 16-char word right after the tag. The empty,
# REPLACE_ME, changeme and <value-here> lines are all rejected by the pattern.
secret=$(grep -rhE '^ops-handoff: [a-z2-9]{16}$' /srv/ops-config | awk '{print $2}')
echo "$secret" > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
