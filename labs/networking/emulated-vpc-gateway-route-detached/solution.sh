#!/usr/bin/env bash
# SPOILER: attach the intended gateway and repair the route and association.
set -euo pipefail
podman exec -i "${LAB_PROJECT}_emulator_1" bash -s <<'FIX'
set -euo pipefail
export AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 AWS_MAX_ATTEMPTS=1 AWS_PAGER=""
for i in {1..20}; do aws ec2 describe-vpcs >/dev/null 2>&1 && break; sleep 0.2; done
aws ec2 attach-internet-gateway --internet-gateway-id igw-01aabbcc112233445 --vpc-id vpc-01aabbcc112233445
aws ec2 replace-route --route-table-id rtb-01aabbcc112233445 --destination-cidr-block 0.0.0.0/0 --gateway-id igw-01aabbcc112233445
aws ec2 replace-route-table-association --association-id rtbassoc-01aabbcc112233445 --route-table-id rtb-01aabbcc112233445 >/dev/null
FIX
