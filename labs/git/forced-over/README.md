# forced-over: missing inventory updates

**Level:** Medium · **Time:** 30m · **Tags:** git, history

In `~/inventory`, a teammate replaced the shared `develop` history. Three commits are missing from origin: one yours and two Nina's. Ravi's two commits are there. Others already have the current shared history.

**Task:**

- Restore all three missing commits on origin `develop`, preserving each author, subject and change, and keep Ravi's two commits exactly as published.
- Keep origin `main` unchanged and make local `develop` match origin `develop`.

Check: `make lab-check NAME=forced-over` (from the repo root, on your host).
