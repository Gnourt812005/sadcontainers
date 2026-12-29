# one-file-back: recover disk alerts

**Level:** Easy · **Time:** 15m · **Tags:** git, history

In `~/alerts`, the disk rules on `main` no longer work. The latest full release was `v2.1`; `v2.2-rc1` is a release candidate, not a release. The other recent updates are still needed.

**Task:**

- Make `rules/disk.conf` on `main` exactly match `v2.1` while keeping every other file as it was on the original `main` tip.
- Keep the original `main` history and all tags unchanged. Publish the result to origin `main`, with local and origin `main` at the same commit.

Check: `make lab-check NAME=one-file-back` (from the repo root, on your host).
