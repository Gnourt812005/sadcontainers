# compose-worker-autorestart-disabled: conversion service outage

**Level:** Medium · **Time:** 25m · **Tags:** docker, podman, supervisord

The conversion API behind `http://127.0.0.1:8479` is unavailable after a
worker exit, although its container remains running. Monitoring also reports
the service as unhealthy.

**Task:** restore conversions and healthy monitoring. Requests such as
`curl -f 'http://127.0.0.1:8479/convert?text=hello'` should return `HELLO`.
The service must recover within twenty seconds after worker exits, including
after the stack is recreated. Keep application source unchanged and preserve
the companion proxy. Make the repair persist in this stack's files.

Your shell is on the host, in the stack's working directory.
The check deliberately exits workers and recreates the stack.

Check: `make lab-check NAME=compose-worker-autorestart-disabled` (from the repo root,
on your host).
