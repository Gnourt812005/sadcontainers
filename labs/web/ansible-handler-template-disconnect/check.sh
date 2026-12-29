#!/usr/bin/env bash
# SPOILER: exercise the deployment and its idempotence, then inspect the live response.
set -euo pipefail
cd /srv/harbor-deploy || { echo 'deployment directory is missing'; exit 1; }
export ANSIBLE_NOCOLOR=1 ANSIBLE_FORCE_COLOR=0
if ! timeout 4s ansible-playbook site.yml >/dev/null 2>&1; then
  echo 'deployment failed'; exit 1
fi
if ! output=$(timeout 4s ansible-playbook site.yml 2>&1); then
  echo 'second deployment failed'; exit 1
fi
if ! grep -Eq '^harbor[[:space:]]+:.*changed=0[[:space:]].*failed=0([[:space:]]|$)' <<<"$output"; then
  echo 'second deployment is not idempotent'; exit 1
fi
if ! systemctl is-active --quiet nginx || ! nginx -t >/dev/null 2>&1; then
  echo 'nginx is not active with valid configuration'; exit 1
fi
if ! expected=$(/usr/bin/python3 -c 'import yaml; print("Harbor release: " + str(yaml.safe_load(open("release.yml"))["release"]))' 2>/dev/null); then
  echo 'release manifest cannot be read'; exit 1
fi
if ! actual=$(curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8643/); then
  echo 'site is not responding'; exit 1
fi
[[ $actual == "$expected" ]] || { echo 'site does not serve the declared release'; exit 1; }
