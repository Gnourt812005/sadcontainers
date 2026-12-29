#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# Remove ls itself (the binary, not an alias), so the learner has to search with
# find, globs and stat. Nothing in the check or lab tooling needs ls.
rm -f /bin/ls /usr/bin/ls

hex() { od -An -N4 -tx4 /dev/urandom | tr -d ' \n'; }
pick() { local -n arr=$1; echo "${arr[RANDOM % ${#arr[@]}]}"; }

areas=(finance hr engineering operations sales legal support)
stages=(raw staged published old)
years=(2021 2022 2023 2024 2025)

root=/srv/archive
mkdir -p "$root"

# Filler: a few dozen unrelated CSVs spread over the tree, so a plain look in one folder is not enough.
for _ in $(seq 1 60); do
  d="$root/$(pick areas)/$(pick stages)/$(pick years)"
  mkdir -p "$d"
  echo "id,amount" > "$d/batch-$(hex).csv"
done

# The real target and a decoy sit side by side. The decoy differs only by the case of its
# first letter; find -name is case-sensitive, so only the target matches an exact name.
h=$(hex)
target="export-$h.csv"
decoy="Export-$h.csv"
dir="$root/$(pick areas)/$(pick stages)/$(pick years)/q$((RANDOM % 4 + 1))"
mkdir -p "$dir"
printf 'id,amount\n1,1200\n2,845\n' > "$dir/$target"
printf 'id,amount\n' > "$dir/$decoy"

# The target name lives in a root-only file, so check.sh can recompute the answer from the tree
# without the learner being able to read the answer out of the lab.
install -d -m 700 /var/lib/lab-find
printf '%s\n' "$target" > /var/lib/lab-find/target
chmod 600 /var/lib/lab-find/target

# The learner's ticket: the only place the name appears.
cat > /home/learner/ticket.txt <<T
Ticket: finance export from the last archive run
Finance needs the export file from the last archive run.
File name: $target
It was archived somewhere under /srv/archive.
Write its absolute path (starting with /) to /home/learner/answer.txt.
T
chown learner:learner /home/learner/ticket.txt
rm -f /home/learner/answer.txt
