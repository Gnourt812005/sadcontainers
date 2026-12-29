# bad-release: a broken checkout release

**Level:** Medium · **Time:** 30m · **Tags:** git, history

In `~/checkout`, the three-commit `feature/express-pay` was merged into shared `main` and broke `./smoke.sh`. Two teammates added work afterward, and others have already pulled `main`.

**Task:**

- Remove the whole express-pay feature from local and origin `main`, preserving the existing shared history and both later teammates' changes.
- Keep local `main` equal to origin `main`, with `./smoke.sh` passing on the pushed version.

Check: `make lab-check NAME=bad-release` (from the repo root, on your host).
