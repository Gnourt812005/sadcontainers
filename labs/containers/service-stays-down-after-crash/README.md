# service-stays-down-after-crash: labels stop after an error

**Level:** Easy · **Time:** 15m · **Tags:** docker, podman

The label API at `http://127.0.0.1:8942/` occasionally stops after a fatal error and stays down until someone starts it again. The maintenance endpoint `POST /simulate-fatal` reproduces the error.

**Task:** make the API answer again automatically after each of two consecutive fatal errors, with a new process start ID each time. Keep the app code unchanged. The one-time `migrate` service must stay finished: exited successfully, and never restarted automatically. Preserve the API's recovery behavior across container recreation.

Your shell is in a working copy of the stack; its project is `lab-service-stays-down-after-crash` and its services are in `compose.yaml`.

Check: `make lab-check NAME=service-stays-down-after-crash` (from the repo root, on your host).
