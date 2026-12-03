#!/usr/bin/env bash
# update-inventory.sh
# Updates playbooks/inventory with dynamic IPs from terraform output.
# Must be run after terraform apply, from the terraform/ directory.
#
# Usage: ./scripts/update-inventory.sh [--dry-run]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(dirname "$SCRIPT_DIR")"
INVENTORY_FILE="${TERRAFORM_DIR}/../playbooks/inventory"

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
fi

# Read IPs from terraform output
CLIENT_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw client_ip)
WEB_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw web_ip)
DB_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw db_ip)

if [ -z "$CLIENT_IP" ] || [ -z "$WEB_IP" ] || [ -z "$DB_IP" ]; then
  echo "ERROR: Could not read all IPs from terraform output. Are VMs running?" >&2
  exit 1
fi

# Build new inventory content (ansible_user=ubuntu for Multipass)
NEW_INVENTORY=$(cat <<EOF
web1 ansible_host=${WEB_IP}
db1 ansible_host=${DB_IP}

[webservers]
web1

[dbservers]
db1

[datacenter:children]
webservers
dbservers

[datacenter:vars]
ansible_user=ubuntu
EOF
)

if [ "$DRY_RUN" = true ]; then
  echo "=== DRY RUN: Would update ${INVENTORY_FILE} ==="
  echo "--- New inventory ---"
  echo "$NEW_INVENTORY"
  echo "--- Existing inventory ---"
  cat "$INVENTORY_FILE" 2>/dev/null || echo "(file does not exist)"
else
  # Backup existing inventory
  if [ -f "$INVENTORY_FILE" ]; then
    cp "$INVENTORY_FILE" "${INVENTORY_FILE}.bak.$(date +%Y%m%d%H%M%S)"
  fi

  printf '%s\n' "$NEW_INVENTORY" > "$INVENTORY_FILE"
  echo "Inventory updated: ${INVENTORY_FILE}"
fi
