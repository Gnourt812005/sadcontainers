# image-deleted-layer-bloat: a heavy guide image

**Level:** Medium · **Time:** 35m · **Tags:** docker, podman

A static guide image exceeds its delivery budget even though its visible document tree is small.

**Task:** Rebuild `guide-web:release` below 140 MiB and restore the guide through port 8397. Every asset in the supplied manifest must remain available with its original contents, including precompressed files. Keep the site running as a non-root user. The stack must still work after recreation.

Check: `make lab-check NAME=image-deleted-layer-bloat` (from the repo root, on your host).
