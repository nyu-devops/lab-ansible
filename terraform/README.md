# Terraform / Multipass Lab Environment

This directory provisions 3 virtual machines using **Terraform** and **Multipass**:

| VM    | Purpose                 | CPUs | Memory | Disk |
|-------|-------------------------|------|--------|------|
| client| Ansible control node    | 2    | 1G     | 10G  |
| web   | Web server              | 1    | 1G     | 10G  |
| db    | Database server         | 1    | 1G     | 10G  |

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) >= 1.0 or [OpenTofu](https://opentofu.org/)
- [Multipass](https://multipass.run/) >= 1.13
- SSH key pair in the parent `keys/` directory (`id_rsa`, `id_rsa.pub`)
  - Generate one with: `cd ../keys && bash create-keys.sh`

## Usage

```bash
# Initialize Terraform (downloads the multipass provider)
terraform init

# Preview changes
terraform plan

# Create the 3 VMs and update the Ansible inventory
terraform apply

# SSH into the client node (Ansible control node)
multipass shell client

# From inside the client VM, verify connectivity
ansible all -i /vagrant/playbooks/inventory -m ping

# Run a playbook from the client VM
cd /vagrant/playbooks
ansible-playbook -i inventory playbook.yaml --check   # dry-run
ansible-playbook -i inventory playbook.yaml           # execute
```

## Destroying the lab

```bash
terraform destroy
```

This removes all 3 VMs and updates the Ansible inventory. The `playbooks/inventory` file is backed up before each update in `playbooks/inventory.bak.*`.

## Updating the inventory manually

If you need to update the inventory after creating VMs:

```bash
./scripts/update-inventory.sh      # update with current IPs
./scripts/update-inventory.sh --dry-run   # preview without writing
```
