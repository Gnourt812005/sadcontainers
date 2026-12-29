#!/usr/bin/env bash
# SPOILER: seeds real local-provider state, then introduces output and variable drift.
set -euo pipefail

project=/srv/service-inventory
mkdir -p "$project/modules/publisher" /var/lib/lab-inventory /var/lib/inventory-retired
install -d -m 700 /var/lib/service-inventory-baseline

cat > "$project/versions.tf" <<'TF'
terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "2.5.2"
    }
  }
}
TF
cat > "$project/main.tf" <<'TF'
variable "publication_directory" {
  type    = string
  default = "/var/lib/lab-inventory"
}

locals {
  inventory = jsondecode(file("${path.module}/inventory-manifest.json"))
}

module "publisher" {
  source                = "./modules/publisher"
  publication_directory = var.publication_directory
  inventory             = local.inventory
}

resource "local_file" "previous" {
  filename        = "/var/lib/lab-inventory/previous.json"
  content         = file("${path.module}/previous-manifest.json")
  file_permission = "0644"

  lifecycle {
    prevent_destroy = true
  }
}

output "inventory_path" {
  value = module.publisher.inventory_path
}
TF
cat > "$project/modules/publisher/main.tf" <<'TF'
terraform {
  required_providers {
    local = {
      source = "hashicorp/local"
    }
  }
}

variable "publication_directory" {
  type = string
}

variable "inventory" {
  type = object({
    revision = number
    services = list(object({
      name     = string
      endpoint = string
      replicas = number
    }))
  })
}

resource "local_file" "document" {
  filename        = "${var.publication_directory}/services.json"
  content         = jsonencode(var.inventory)
  file_permission = "0644"
}
TF
cat > "$project/modules/publisher/outputs.tf" <<'TF'
output "inventory_path" {
  value = local_file.document.filename
}
TF
cat > "$project/previous-manifest.json" <<'JSON'
{
  "revision": 17,
  "services": [
    {"name": "dispatch", "endpoint": "http://dispatch.lab:8127", "replicas": 1}
  ]
}
JSON
cp "$project/previous-manifest.json" "$project/inventory-manifest.json"

# Seed an actual deployment, not a hand-written approximation of provider state.
cd "$project"
terraform init -input=false -no-color >/dev/null
terraform apply -input=false -auto-approve -no-color >/dev/null
terraform show -json | jq -er '
  .values.root_module.resources[]
  | select(.address == "local_file.previous") | .values.id
' > /var/lib/service-inventory-baseline/previous-id
cp previous-manifest.json /var/lib/service-inventory-baseline/previous.json

cat > "$project/inventory-manifest.json" <<'JSON'
{
  "revision": 18,
  "services": [
    {"name": "dispatch", "endpoint": "http://dispatch.lab:8127", "replicas": 3},
    {"name": "routing", "endpoint": "http://routing.lab:8239", "replicas": 2},
    {"name": "telemetry", "endpoint": "http://telemetry.lab:8347", "replicas": 1}
  ]
}
JSON
cp inventory-manifest.json /var/lib/service-inventory-baseline/approved.json

# Both faults are ordinary project files visible during investigation.
sed -i 's/local_file.document.filename/local_file.inventory.filename/' modules/publisher/outputs.tf
cat > "$project/environment.auto.tfvars" <<'TF'
publication_directory = "/var/lib/inventory-retired"
TF

chown -R learner:learner "$project" /var/lib/lab-inventory /var/lib/inventory-retired
