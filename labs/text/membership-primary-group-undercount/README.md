# membership-primary-group-undercount: access review roster

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash

An access review needs a reliable list of rostered accounts that belong to at least three distinct groups. The source files are in `/srv/access-review/`: `roster.csv` has `username,primary_group` records, and `memberships.csv` has `group,username` records. Neither file has a header.

**Task:** Write the qualifying usernames to `/srv/access-review/group-overlap.txt`, one per line, with no duplicates and in bytewise alphabetical order.

Check: `make lab-check NAME=membership-primary-group-undercount` (from the repo root, on your host).
