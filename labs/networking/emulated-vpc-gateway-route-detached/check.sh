#!/usr/bin/env bash
# SPOILER: verify persistent resource identity and routing through the local API.
set -euo pipefail
emulator="${LAB_PROJECT}_emulator_1"
auditor="${LAB_PROJECT}_audit_1"
fail() { echo "$1"; exit 1; }
# A restart checks that the configuration is persisted, not just in process memory.
podman restart -t 1 "$emulator" >/dev/null || fail 'Emulator could not restart'
for i in {1..20}; do
  if podman exec "$emulator" env AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 AWS_MAX_ATTEMPTS=1 aws ec2 describe-vpcs >/dev/null 2>&1; then break; fi
  sleep 0.2
done
podman exec -i "$emulator" bash -s <<'CHECK' || fail 'The expected resources or route are missing'
set -euo pipefail
export AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 AWS_MAX_ATTEMPTS=1 AWS_PAGER=""
aws ec2 describe-vpcs --output json | python3 -c 'import json,sys; assert any(x["VpcId"]=="vpc-01aabbcc112233445" for x in json.load(sys.stdin)["Vpcs"])'
aws ec2 describe-subnets --output json | python3 -c 'import json,sys; assert any(x["SubnetId"]=="subnet-01aabbcc112233445" and x["VpcId"]=="vpc-01aabbcc112233445" for x in json.load(sys.stdin)["Subnets"])'
aws ec2 describe-internet-gateways --output json | python3 -c 'import json,sys; assert any(g["InternetGatewayId"]=="igw-01aabbcc112233445" and any(a["VpcId"]=="vpc-01aabbcc112233445" and a["State"]=="available" for a in g["Attachments"]) for g in json.load(sys.stdin)["InternetGateways"])'
aws ec2 describe-route-tables --output json | python3 -c 'import json,sys; assert any(t["RouteTableId"]=="rtb-01aabbcc112233445" and t["VpcId"]=="vpc-01aabbcc112233445" and any(a.get("SubnetId")=="subnet-01aabbcc112233445" and a.get("AssociationState",{}).get("State")=="associated" for a in t["Associations"]) and any(r.get("DestinationCidrBlock")=="0.0.0.0/0" and r.get("GatewayId")=="igw-01aabbcc112233445" and r.get("State")=="active" for r in t["Routes"]) for t in json.load(sys.stdin)["RouteTables"])'
CHECK
# The auditor is a one-shot service; wait for any initial run before starting it again.
podman wait "$auditor" >/dev/null || fail 'Auditor did not finish'
podman start -a "$auditor" || fail 'Auditor failed'
