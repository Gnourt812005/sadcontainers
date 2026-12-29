#!/usr/bin/env bash
# SPOILER: require matching documents, retained state, a successful apply, and an empty plan.
set -euo pipefail

# Bound provider startup and all CLI operations together, including broken configurations.
set +e
timeout --kill-after=0.5s 9s bash <<'CHECK'
set -euo pipefail
fail() { echo "$*"; exit 1; }
# Exercise the same account as the learner and keep state files owned by it.
terraform() {
  sudo -u learner env TF_CLI_CONFIG_FILE=/etc/terraform.rc CHECKPOINT_DISABLE=1 \
    TF_IN_AUTOMATION=1 /usr/local/bin/terraform "$@"
}
project=/srv/service-inventory
baseline=/var/lib/service-inventory-baseline
cd "$project" || fail 'the inventory project is missing'
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

cmp -s inventory-manifest.json "$baseline/approved.json" &&
  cmp -s previous-manifest.json "$baseline/previous.json" ||
  fail 'a supplied inventory manifest was changed'
cmp -s /var/lib/lab-inventory/previous.json "$baseline/previous.json" ||
  fail 'the previously managed inventory is missing or changed'

terraform validate -no-color >"$scratch/validate" 2>&1 ||
  fail 'the project still fails validation'
# Do this before applying: the checker must not finish an unapplied repair itself.
terraform plan -input=false -lock-timeout=1s -no-color -detailed-exitcode \
  >"$scratch/plan" 2>&1 || fail 'the project still has errors or pending changes'

[[ -f /var/lib/lab-inventory/services.json ]] || fail 'the published inventory is missing'
jq -e --slurpfile expected "$baseline/approved.json" '. == $expected[0]' \
  /var/lib/lab-inventory/services.json >/dev/null 2>&1 ||
  fail 'the published inventory does not match the approved manifest'

terraform show -json >"$scratch/state" 2>/dev/null || fail 'the project state cannot be read'
# Check provider-backed publication as well as the visible file; copying JSON alone
# or removing resources from state must not hide the unfinished deployment.
jq -e --arg retained "$(cat "$baseline/previous-id")" \
  --slurpfile expected "$baseline/approved.json" '
  .values as $v
  | ($v.outputs.inventory_path.value == "/var/lib/lab-inventory/services.json")
    and ([$v.root_module.resources[]?
          | select(.type == "local_file"
                   and .values.filename == "/var/lib/lab-inventory/previous.json"
                   and .values.id == $retained)] | length == 1)
    and ([$v.root_module | recurse(.child_modules[]?) | .resources[]?
          | select(.type == "local_file"
                   and .values.filename == "/var/lib/lab-inventory/services.json")
          | .values.content | fromjson | select(. == $expected[0])] | length == 1)
' "$scratch/state" >/dev/null 2>&1 ||
  fail 'state does not retain the previous inventory and the approved publication'

terraform apply -input=false -lock-timeout=1s -auto-approve -no-color \
  >"$scratch/apply" 2>&1 || fail 'apply does not succeed'
terraform plan -input=false -lock-timeout=1s -no-color -detailed-exitcode \
  >"$scratch/final-plan" 2>&1 || fail 'the plan after apply is not empty'
CHECK
status=$?
set -e
if [[ $status == 124 || $status == 137 ]]; then
  echo 'the inventory check exceeded its time limit'
fi
exit "$status"
