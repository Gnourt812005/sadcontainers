# commit-blocked: a webshop change cannot be committed

**Level:** Medium · **Time:** 30m · **Tags:** git, hooks

In `~/webshop`, your staged change for ticket SHOP-42 cannot be committed. The team's checks must remain in place.

**Task:**

- Publish the staged change and a valid shipping configuration on origin `main`, preserving the original main history and all other project files.
- Keep the team's checks and their configuration unchanged; the published project must pass those checks.
- Follow the team's commit message policy for every new commit. Make local `main` match origin `main`.

Check: `make lab-check NAME=commit-blocked` (from the repo root, on your host).
