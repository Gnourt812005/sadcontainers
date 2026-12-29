# script-wont-run: deployment from a fresh clone

**Level:** Easy · **Time:** 15m · **Tags:** git, files

In `~/site-tools`, the deployment tool works for its author, but `./deploy.sh` fails in a fresh clone.

**Task:**

- Make `./deploy.sh` run successfully in a fresh clone of origin `main`, without changing any file contents.
- Keep executable permissions only on files run directly by the project. Keep the original main history, and make local and origin `main` match.

Check: `make lab-check NAME=script-wont-run` (from the repo root, on your host).
