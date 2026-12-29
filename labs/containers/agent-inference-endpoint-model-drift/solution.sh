#!/usr/bin/env bash
# SPOILER: point at the backend service, use the served model, disable streaming,
# give the container user /out in the image, and recreate the volumes so they pick it up.
set -euo pipefail
sed -i 's#http://127.0.0.1:11434#http://backend:11434#; s#triage-mini:7b#triage-mini:q4#; s#OLLAMA_STREAM: "true"#OLLAMA_STREAM: "false"#' compose.yaml
sed -i 's#chown agent /in$#chown agent /in /out#' Containerfile
podman-compose -p "$LAB_PROJECT" down -v -t 0
podman-compose -p "$LAB_PROJECT" up -d --build
