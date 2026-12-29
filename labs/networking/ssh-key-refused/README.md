# ssh-key-refused: key login to deploy is refused

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, ssh

A deploy job on this box logs in as `deploy@127.0.0.1` with your SSH key.
Since the last change window that login is refused, yet the key pair and the
authorized key both look present.

**Task:** make key-based login as `deploy` work again, from the `learner` account.
Don't create a new user and don't replace the key pair.

Check: `make lab-check NAME=ssh-key-refused` (from the repo root, on your host).
