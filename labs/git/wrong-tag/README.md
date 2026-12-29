# wrong-tag: exporter release points at an older build

**Level:** Medium · **Time:** 25m · **Tags:** git, tags

In `~/exporter`, the published `v3.2.0` release gives people a build reporting version 3.1.0. Release tags here are annotated.

**Task:**

- Make local and origin `v3.2.0` annotated tags on the commit that set `VERSION` to `3.2.0`.
- Leave all branches and the other release tags unchanged.

Check: `make lab-check NAME=wrong-tag` (from the repo root, on your host).
