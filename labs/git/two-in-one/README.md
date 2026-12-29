# two-in-one: separate profile changes

**Level:** Medium · **Time:** 30m · **Tags:** git, branches

In `~/portal`, your local `feature/profile` contains five commits for dark mode and avatars. The reviewer needs each feature separately.

**Task:**

- Put `feature/dark-mode` and `feature/avatars` on origin, each based on the original `main` with no merge commits.
- Give each branch exactly its own complete feature and the original project, leaving origin `main` unchanged. Dark mode includes its stylesheet and display preferences; avatars include their profile script and preferences.

Check: `make lab-check NAME=two-in-one` (from the repo root, on your host).
