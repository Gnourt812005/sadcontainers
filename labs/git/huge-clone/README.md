# huge-clone: a handbook with heavy baggage

**Level:** Hard · **Time:** 40m · **Tags:** git, history

Your team keeps its shift handbook in `~/handbook`. The current files are small, but a full clone from origin transfers about 30 MB. The team has approved a one-time history rewrite to reduce that cost.

**Task:**

- Make a fresh full clone of origin, including all branches and tags, take less than 2 MB on disk.
- Keep branches `main` and `release/1.x` and tags `v1.0` and `v1.1`. On each, preserve the number and order of commits, their subjects, authors and author dates, and every file at the tip, including `images/logo.png`.
- Publish the rewritten history to origin.

Check: `make lab-check NAME=huge-clone` (from the repo root, on your host).
