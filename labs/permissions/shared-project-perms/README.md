# shared-project-perms: a team folder that doesn't behave

**Level:** Easy · **Time:** 30m · **Tags:** linux-bash, bash

Three team members (`mara`, `tomas`, `ines`) share `/srv/team-atlas`.
Files one of them creates can't be edited by the others, and anyone can delete anyone's files.

**Task:** make `/srv/team-atlas` work as a shared folder. Whatever a member creates there
should be editable by the other members, and a member should not be able to delete
another member's file. Don't change who belongs to which group, and don't make the
folder world-writable.

Check: `make lab-check NAME=shared-project-perms` (from the repo root, on your host).
