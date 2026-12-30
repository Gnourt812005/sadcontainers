# deployments-end-in-forced-kills: invoice jobs interrupted by deployments

**Level:** Medium · **Time:** 30m · **Tags:** docker, podman, bash

Deployments of the invoice renderer at `http://127.0.0.1:8945` take the full stop timeout and discard the job in progress.

**Task:** ensure a deployment can stop the renderer while a job is running: the job must finish in about four seconds, its output must be complete, the renderer must record that it drained and exit with status 0. Keep the startup setup step working on each start. Preserve the behavior when the stack is recreated.

Your shell is on the host in a working copy of the stack. The Compose project is `lab-deployments-end-in-forced-kills`.

Check: `make lab-check NAME=deployments-end-in-forced-kills` (from the repo root, on your host). The check recreates and then stops the service.
