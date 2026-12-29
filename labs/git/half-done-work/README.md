# half-done-work: an urgent support address

**Level:** Easy · **Time:** 20m · **Tags:** git, working-tree

In `~/storefront` you are working on `feature/search`. Your unfinished search work includes an edit to `config/site.env` and a new `search-notes.txt`. The support address in `config/site.env` is wrong; it should be `help@shop.example.test`.

**Task:**

- Add exactly one commit to `origin/main` that changes only the support address to `help@shop.example.test`.
- Return to `feature/search` with its original commits and all unfinished work present and uncommitted, including `search-notes.txt`.
- Leave no saved unfinished work in the stash.

Check: `make lab-check NAME=half-done-work` (from the repo root, on your host).
