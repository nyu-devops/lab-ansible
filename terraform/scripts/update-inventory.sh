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

# Read IPs from terraform output
CLIENT_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw client_ip)
WEB_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw web_ip)
DB_IP=$(terraform -chdir="$TERRAFORM_DIR" output -raw db_ip)

if [ -z "$CLIENT_IP" ] || [ -z "$WEB_IP" ] || [ -z "$DB_IP" ]; then
  echo "ERROR: Could not read all IPs from terraform output. Are VMs running?" >&2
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
    TEMP_HOSTS="/tmp/update-hosts-multipass-${vm}.sh"
    cat > "$TEMP_HOSTS" <<'INNER_SCRIPT'
#!/bin/bash
sed -i '/web1/d;/db1/d;/multipass-vm/d' /etc/hosts
echo "$(multipass info client --format json | python3 -c 'import sys,json; print(json.loads(sys.stdin.read())["info"]["client"]["ipv4"][0]')")    client client    # multipass-vm" >> /etc/hosts
echo "$(multipass info web --format json | python3 -c 'import sys,json; print(json.loads(sys.stdin.read())["info"]["web"]["ipv4"][0]')")    web1 web         # multipass-vm" >> /etc/hosts
echo "$(multipass info db --format json | python3 -c 'import sys,json; print(json.loads(sys.stdin.read())["info"]["db"]["ipv4"][0]')")    db1 db           # multipass-vm" >> /etc/hosts
INNER_SCRIPT
    multipass upload "$TEMP_HOSTS" "${vm}:/tmp/update-hosts.sh"
    multipass exec "${vm}" -- bash -c 'bash /tmp/update-hosts.sh && rm /tmp/update-hosts.sh'
    rm -f "$TEMP_HOSTS"
  done
  echo "All VMs /etc/hosts updated."

  # Copy SSH private key to all VMs so ssh between them works without prompting
  for vm in client web db; do
    if [ ! -f "${REPO_ROOT}/keys/id_rsa" ]; then
      echo "WARNING: ${REPO_ROOT}/keys/id_rsa not found. Run keys/create-keys.sh first." >&2
      continue
    fi
    TEMP_KEY="/tmp/multipass-ssh-key-${vm}"
    cp "${REPO_ROOT}/keys/id_rsa" "$TEMP_KEY"
    multipass upload "$TEMP_KEY" "${vm}:/tmp/ssh-key-upload"
    multipass exec "${vm}" -- bash -c 'mkdir -p ~/.ssh && chmod 700 ~/.ssh && cp /tmp/ssh-key-upload ~/.ssh/id_rsa && chmod 600 ~/.ssh/id_rsa && rm /tmp/ssh-key-upload && ssh-keygen -A 2>/dev/null || true'
    echo "SSH key copied to ${vm} VM."
    rm -f "$TEMP_KEY"
  done

  # Configure SSH on all VMs to use the identity automatically for web1/db1
  for vm in client web db; do
    TEMP_SSH="/tmp/config-ssh-multipass-${vm}.sh"
    cat > "$TEMP_SSH" <<INNER_EOF
#!/bin/bash
cat >> ~/.ssh/config <<SSH_EOF
Host web1 db1
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
SSH_EOF
chmod 600 ~/.ssh/config 2>/dev/null || true
INNER_EOF
    multipass upload "$TEMP_SSH" "${vm}:/tmp/config-ssh.sh"
    multipass exec "${vm}" -- bash -c 'bash /tmp/config-ssh.sh && rm /tmp/config-ssh.sh'
    echo "SSH config updated on ${vm}."
  done

  echo ""
  echo "=== Setup complete ==="
  echo "Run: multipass shell client"
  echo "Then: ssh ubuntu@web1  (passwordless)"
fi
