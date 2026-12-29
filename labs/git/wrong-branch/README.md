# wrong-branch: discount work on main

**Level:** Easy · **Time:** 15m · **Tags:** git, branches

You built the bulk discount in `~/pricing-api` as three commits on local `main`. You never pushed them. You also have an unfinished edit in `README.md`.

**Task:**

- Put the three commits, with their authors, contents and order preserved, on `feature/bulk-discount` locally and on `origin`, building on the original `main`.
- Restore local `main` to match the original `origin/main`, and leave `origin/main` unchanged.
- Keep the unfinished edit in the working tree or committed on the local feature branch.

Check: `make lab-check NAME=wrong-branch` (from the repo root, on your host).
