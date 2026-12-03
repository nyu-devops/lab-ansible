#!/usr/bin/env bash
# update-inventory.sh
# Updates playbooks/inventory with dynamic IPs from terraform output.
# Also updates /etc/hosts on all VMs so SSH hostname resolution works.
# Copies the repo's SSH private key to all VMs for passwordless SSH between them.
# Must be run after terraform apply, from the terraform/ directory.
#
# Usage: ./scripts/update-inventory.sh [--dry-run]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(dirname "$TERRAFORM_DIR")"
INVENTORY_FILE="${TERRAFORM_DIR}/../playbooks/inventory"

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
fi

# Read IPs directly from Multipass (not terraform state).
# This avoids a race condition: local-exec runs during terraform apply,
# before state is finalized. multipass info works immediately.
CLIENT_IP=$(multipass info client --format json | python3 -c "import sys,json; print(json.loads(sys.stdin.read())['info']['client']['ipv4'][0])")
WEB_IP=$(multipass info web --format json | python3 -c "import sys,json; print(json.loads(sys.stdin.read())['info']['web']['ipv4'][0])")
DB_IP=$(multipass info db --format json | python3 -c "import sys,json; print(json.loads(sys.stdin.read())['info']['db']['ipv4'][0])")

if [ -z "$CLIENT_IP" ] || [ -z "$WEB_IP" ] || [ -z "$DB_IP" ]; then
  echo "ERROR: Could not read all IPs from multipass. Are VMs running?" >&2
  exit 1
fi

echo "Dynamic IPs:"
echo "  client: ${CLIENT_IP}"
echo "  web:    ${WEB_IP}"
echo "  db:     ${DB_IP}"

# Build new inventory content (ansible_user=ubuntu for Multipass)
NEW_INVENTORY="web1 ansible_host=${WEB_IP}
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
"

if [ "$DRY_RUN" = true ]; then
  echo ""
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

  # Update /etc/hosts on ALL VMs so SSH hostname resolution works between them
  for vm in client web db; do
    multipass exec "${vm}" -- bash -c 'sed -i "/web1/d;/db1/d;/multipass-vm/d" /etc/hosts'
    multipass exec "${vm}" -- bash -c "echo '${CLIENT_IP}   client client    # multipass-vm' >> /etc/hosts"
    multipass exec "${vm}" -- bash -c "echo '${WEB_IP}      web1 web         # multipass-vm' >> /etc/hosts"
    multipass exec "${vm}" -- bash -c "echo '${DB_IP}       db1 db           # multipass-vm' >> /etc/hosts"
  done
  echo "All VMs /etc/hosts updated."

  # Copy SSH private key to all VMs so ssh between them works without prompting
  if [ ! -f "${REPO_ROOT}/keys/id_rsa" ]; then
    echo "WARNING: ${REPO_ROOT}/keys/id_rsa not found. Run keys/create-keys.sh first." >&2
  else
    for vm in client web db; do
      TEMP_KEY="/tmp/multipass-ssh-key-${vm}"
      cp "${REPO_ROOT}/keys/id_rsa" "$TEMP_KEY"
      multipass upload "$TEMP_KEY" "${vm}:/tmp/ssh-key-upload"
      multipass exec "${vm}" -- bash -c 'mkdir -p ~/.ssh && chmod 700 ~/.ssh && cp /tmp/ssh-key-upload ~/.ssh/id_rsa && chmod 600 ~/.ssh/id_rsa && rm /tmp/ssh-key-upload'
      echo "SSH key copied to ${vm} VM."
      rm -f "$TEMP_KEY"
    done

    # Configure SSH on all VMs to use the identity automatically for web1/db1
    for vm in client web db; do
      multipass exec "${vm}" -- bash -c 'cat >> ~/.ssh/config <<EOF
Host web1 db1
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
chmod 600 ~/.ssh/config'
      echo "SSH config updated on ${vm}."
    done
  fi

  echo ""
  echo "=== Setup complete ==="
  echo "Run: multipass shell client"
  echo "Then: ssh ubuntu@web1  (passwordless)"
fi
