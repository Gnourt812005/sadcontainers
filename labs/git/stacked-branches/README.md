# stacked-branches: ledger export review

**Level:** Hard · **Time:** 40m · **Tags:** git, branches, history

You built CSV export in `~/ledger` while a teammate was finishing the parser. Their reviewed parser is now on `origin/main`, and their branch is gone. Your `feature/export` review includes their old work again, and combining it with `main` produces conflicts.

**Task:**

- Make local and origin `feature/export` identical, with exactly your three commits directly above the current `origin/main`: `Add CSV export`, `Add export header`, then `Add export total`. Preserve their subjects, order and author, Sam Learner <sam@example.test>, with no parser commits in that sequence.
- Leave origin `main` unchanged. Keep its parser and `test.sh` unchanged in the final export version.
- Keep the CSV export working: `./export.sh --header --total sample.ledger` must print the account/cents header, both sample records, and their total. Make the unchanged `./test.sh` pass on the pushed version.

Check: `make lab-check NAME=stacked-branches` (from the repo root, on your host).
