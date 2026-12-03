#!/usr/bin/env bash
# update-inventory.sh
# Updates playbooks/inventory with dynamic IPs from terraform output.
# Also updates /etc/hosts on all VMs so SSH hostname resolution works.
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

# Read IPs directly from Multipass (not terraform state - avoid race condition).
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

  # Update /etc/hosts on ALL VMs so SSH hostname resolution works between them.
  for vm in client web db; do
    multipass exec "${vm}" -- bash -c "grep -v '/multipass-vm' /etc/hosts > /tmp/hosts-tmp && sudo mv /tmp/hosts-tmp /etc/hosts"
    multipass exec "${vm}" -- bash -c "echo '${CLIENT_IP}   client client    # multipass-vm' | sudo tee -a /etc/hosts >/dev/null"
    multipass exec "${vm}" -- bash -c "echo '${WEB_IP}      web1 web         # multipass-vm' | sudo tee -a /etc/hosts >/dev/null"
    multipass exec "${vm}" -- bash -c "echo '${DB_IP}       db1 db           # multipass-vm' | sudo tee -a /etc/hosts >/dev/null"
  done
  echo "All VMs /etc/hosts updated."

  # Distribute SSH private key to all VMs for passwordless SSH between them.
  # cloud-init already injected the public key into authorized_keys on each VM.
  # We use 'cat file | base64 | multipass exec -- bash -c "base64 -d > ..."' because:
  # - piping stdin works through multipass exec (command-line arguments have length limits)
  if [ ! -f "${REPO_ROOT}/keys/id_rsa" ]; then
    echo "WARNING: ${REPO_ROOT}/keys/id_rsa not found. Run keys/create-keys.sh first." >&2
  else
    PUB_KEY=$(awk '{print $1, $2}' "${REPO_ROOT}/keys/id_rsa.pub")

    for vm in client web db; do
      multipass exec "${vm}" -- bash -c 'mkdir -p ~/.ssh && chmod 700 ~/.ssh'
      # Distribute private key via stdin pipe (avoids command-line length limits)
      cat "${REPO_ROOT}/keys/id_rsa" | base64 | multipass exec "${vm}" -- bash -c 'base64 -d > /home/ubuntu/.ssh/id_rsa && chmod 600 /home/ubuntu/.ssh/id_rsa'
      # Append public key to authorized_keys (in case cloud-init didn't include it)
      multipass exec "${vm}" -- bash -c "echo '${PUB_KEY}' >> /home/ubuntu/.ssh/authorized_keys"

      # Configure SSH identity for web1/db1 connections
      multipass exec "${vm}" -- bash -c 'cat >> ~/.ssh/config <<EOF
Host web1 db1
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF'

      echo "SSH key and config distributed to ${vm}."
    done
  fi

  echo ""
  echo "=== Setup complete ==="
  echo "Run: multipass shell client"
  echo "Then: ssh ubuntu@web1  (passwordless)"
fi
