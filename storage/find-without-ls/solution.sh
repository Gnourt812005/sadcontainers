#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Read the name from the ticket, search the tree by exact name, and write the one absolute path.
name=$(sed -n 's/^File name: //p' /home/learner/ticket.txt)
find /srv/archive -type f -name "$name" > /home/learner/answer.txt
chown learner:learner /home/learner/answer.txt
