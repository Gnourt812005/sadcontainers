# dedupe-identical: the same pictures, stored many times

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, linux-other

`/srv/photos` holds several copies of the same pictures, and the disk is filling up.
Nobody has time to read through the tree by hand.

**Task:** reclaim the space without losing anything. Every path under `/srv/photos` must still exist with its bytes unchanged, and files with identical content must be stored only once on disk. Only truly identical files may be merged. Do **not** delete any file.

Check: `make lab-check NAME=dedupe-identical` (from the repo root, on your host).
