# second-merge: tracking is incomplete

**Level:** Medium · **Time:** 30m · **Tags:** git, history

In `~/shipping`, `feature/tracking` was included in `main`, then taken out because of a bug. The branch has a fix and was included again, but `./track.sh ORDER-12 parcel` still fails. Nina later clarified the delivery region in the dispatch output.

**Task:**

- Add the complete tracking feature and its fix to origin `main` on top of its current history, keeping Nina's dispatch change and origin `feature/tracking` unchanged.
- Make local `main` match origin `main`. Preserve the rest of the project and make the complete `smoke.sh` pass on the pushed version.

Check: `make lab-check NAME=second-merge` (from the repo root, on your host).
