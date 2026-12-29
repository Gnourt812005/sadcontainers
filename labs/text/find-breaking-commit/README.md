# find-breaking-commit: which commit broke the tests?

**Level:** Easy · **Time:** 15m · **Tags:** git, golang, languages, linux-bash

`/home/learner/wordstats` is a small Go project. Its tests passed in the first commit of its history, but `go test ./...` fails at the latest commit. The history has about 40 commits.

**Task:** find the first commit where the tests start failing. Write its full 40-character hash, on one line, to `/home/learner/answer.txt`. Don't change the code or the history.

Check: `make lab-check NAME=find-breaking-commit` (from the repo root, on your host).
