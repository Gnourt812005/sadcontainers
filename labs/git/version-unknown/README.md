# version-unknown: CI cannot report a version

**Level:** Medium · **Time:** 30m · **Tags:** git, ci

In `~/agent`, `./version.sh` reports a version, but `./ci/run.sh` reports `unknown`.

**Task:**

- Make the published `ci/run.sh` report the same version as `version.sh` in a full clone, including after future commits and tags arrive.
- Keep `version.sh` and the original origin `main` history unchanged. Publish the change on `main` and make local and origin `main` match.

Check: `make lab-check NAME=version-unknown` (from the repo root, on your host).
