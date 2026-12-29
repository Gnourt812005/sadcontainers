# ssh-alias-identity-match-command-drift: maintenance access unavailable

**Level:** Hard · **Time:** 35m · **Tags:** linux-bash, ssh, systemd

The `maintbot` service account cannot run its local maintenance probe through
the SSH alias `depot-maint`. The `maintenance-sshd.service` service appears healthy.
The probe normally returns the account name:

```sh
sudo -iu maintbot ssh depot-maint 'id -un'
```

**Task:** restore command execution through this alias as `maintbot`, using
public-key authentication. Keep the maintenance listener on loopback port 2267,
keep password and keyboard-interactive authentication disabled, and preserve
access after the service restarts. Arbitrary maintenance commands must work
from a fresh service-account session, without an SSH agent.

Check: `make lab-check NAME=ssh-alias-identity-match-command-drift` (from the repo root, on your host).
