# noisy-repo: persistent local changes

**Level:** Easy · **Time:** 15m · **Tags:** git, ignore

In `~/newsletter`, every `./build.sh` run and your local settings show up as changes, even though the project lists them as ignored.

**Task:**

- Keep the existing project and example settings on local and origin `main`. Origin `main` must no longer contain `build/` or `config/local.env`; old commits must stay as they are.
- Keep `build/index.html` and your current `config/local.env` values on disk. The working tree must be clean, including after changes to those local files.

Check: `make lab-check NAME=noisy-repo` (from the repo root, on your host).
