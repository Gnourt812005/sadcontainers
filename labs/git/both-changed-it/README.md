# both-changed-it: gateway settings diverged

**Level:** Medium · **Time:** 30m · **Tags:** git, merge

In `~/gateway`, your `feature/timeouts` and the platform team's `main` both changed the orders settings. Your work sets the orders timeout to 45; the platform team set its retries to 4. Your branch also adds the reports upstream.

**Task:**

- Put the current origin `main` history and your changes together on origin `feature/timeouts`, leaving origin `main` unchanged.
- Keep all upstream entries from both branches, with orders timeout 45 and retries 4.
- Leave no conflict markers, and make `./validate.sh` pass on the pushed version. The script must be the same as on `main`.

Check: `make lab-check NAME=both-changed-it` (from the repo root, on your host).
