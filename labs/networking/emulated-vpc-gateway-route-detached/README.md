# emulated-vpc-gateway-route-detached: public subnet audit

**Level:** Medium · **Time:** 30m · **Tags:** aws-cli, docker, podman

A local infrastructure audit reports that the public subnet does not have a valid gateway route. The infrastructure is modeled by a local AWS-compatible API; it does not use cloud credentials or carry real network traffic.

**Task:** restore the public subnet's configuration while preserving the existing resource IDs. The audit must succeed after the stack is restarted.

Run AWS CLI commands inside the emulator container, for example:

```bash
podman exec -it "${LAB_PROJECT}_emulator_1" bash -l
```

The container has its AWS CLI endpoint and test credentials configured. Run the audit with `podman start -a "${LAB_PROJECT}_audit_1"` (the auditor exits after each run).

Check: `make lab-check NAME=emulated-vpc-gateway-route-detached` (from the repo root, on your host).
