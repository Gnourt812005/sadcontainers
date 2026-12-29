# empty-vendor-dir: dashboard theme unavailable

**Level:** Easy · **Time:** 20m · **Tags:** git, dependencies

In `~/dashboard`, `./build.sh` fails because the theme is unavailable. The project README describes where the shared repositories live now.

**Task:**

- Make `./build.sh` work in this clone and in a fresh recursive clone of origin `main`.
- Keep `vendor/theme` as the same recorded theme revision. Preserve the original main history and project files apart from the shared repository location, and make local and origin `main` match.

Check: `make lab-check NAME=empty-vendor-dir` (from the repo root, on your host).
