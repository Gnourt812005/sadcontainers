#!/usr/bin/env bash
# SPOILER: repair the module output and the auto-loaded publication setting, then apply.
set -euo pipefail

sudo -u learner bash <<'FIX'
set -euo pipefail
export TF_CLI_CONFIG_FILE=/etc/terraform.rc CHECKPOINT_DISABLE=1 TF_IN_AUTOMATION=1
cd /srv/service-inventory
sed -i 's/local_file.inventory.filename/local_file.document.filename/' modules/publisher/outputs.tf
sed -i 's|/var/lib/inventory-retired|/var/lib/lab-inventory|' environment.auto.tfvars
terraform validate -no-color
terraform apply -input=false -auto-approve -no-color
FIX
