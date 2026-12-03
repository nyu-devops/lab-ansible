# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## About This Project

NYU graduate course lab for **CSCI-GA.2810-001: DevOps and Agile Methodologies** demonstrating Ansible configuration management across a 3-node infrastructure. Students use the `client` VM (Ansible control node) to run ansible commands against `web` (web server) and `db` (database server).

## Infrastructure Architecture

```
┌─────────┐    ┌──────┐    ┌─────┐
│ client  │───▶│ web1 │◄───│ db1 │
│(ansible)│ssh │apache│    │redis│
└─────────┘    └──────┘    └─────┘
```

**client**: Ansible control node — hosts ansible, sshpass, tree. Mounts repo root at `/vagrant`.
**web1**: Apache web server target.
**db1**: Redis database server target.

### VM Provisioning (two methods)

The lab supports two infrastructure provisioning paths: Terraform/Multipass (recommended) and Vagrant/Docker. Both create the same 3 VMs; inventory (`playbooks/inventory`) is updated by whichever method creates the environment.

#### Terraform + Multipass (primary/recommended, macOS/Linux)
```bash
cd terraform && terraform init && terraform apply
multipass shell client   # enter the control node
```

Terraform config lives in `terraform/` with these files:
- `providers.tf` — todoroff/multipass v2.3.1 + hashicorp/local v2.9.1
- `main.tf` — SSH key data sources + null_resource for inventory update
- `instances.tf` — client (ansible+sshpass+tree, repo mount), web, db VMs
- `outputs.tf` — dynamic IP outputs (client_ip, web_ip, db_ip)
- `scripts/update-inventory.sh` — updates `playbooks/inventory` and `/etc/hosts` on all VMs with dynamic IPs, distributes SSH private key

Key: reads existing `keys/id_rsa` via `local_sensitive_file` data source. The null_resource runs the inventory script as a post-apply step that gets IPs from `multipass info` (not terraform state) and copies the SSH private key to all VMs using piped stdin through `multipass exec`.

#### Vagrant + Docker (fallback)

```bash
vagrant up && vagrant ssh client
```

Vagrantfile in repo root defines 3 VMs using `rofrano/vagrant-provider:debian` Docker containers with synced folder `./ → /vagrant`.

### Ansible Configuration

Located in `playbooks/`:
- **inventory** — INI-style with host groups `[webservers]`, `[dbservers]`, `[datacenter:children]`; SSH user is `ubuntu` for both methods
- **ansible.cfg** — disables host key checking, enables SSH control master (`ControlMaster=auto, ControlPersist=60s`)

## Playbooks (ordered by teaching progression)

| Playbook | Purpose | Targets |
|----------|---------|---------|
| `prechecks.yaml` | Install Python on remote nodes (prerequisite for Ansible to work) | all |
| `playbook.yaml` | Main: apt upgrade, install Apache (web), Redis (db) | all/webservers/dbservers |
| `debugging.yaml` | Demonstrate variable registration and debug module | webservers |
| `python.yaml` | Install Python dev environment + Flask/redis into virtualenv on client | localhost |
| `playbook-example.yaml` | Illustrative LAMP stack example (commented-out MySQL approach) | webservers:dbservers |

## Key Workflows

### Setup lab and run playbooks (Terraform/Multipass path)
```bash
cd terraform && terraform apply        # create VMs + update inventory
multipass shell client                  # enter control node
ansible all -m ping                     # verify connectivity
ansible-playbook prechecks.yaml         # install Python on targets
ansible-playbook playbook.yaml          # run main provisioning
ansible-playbook playbook.yaml --check  # dry-run mode
```

### Setup lab (Vagrant path)
```bash
vagrant up && vagrant ssh client
cd /vagrant/playbooks
ansible-playbook prechecks.yaml         # prerequisite: Python on nodes
ansible-playbook playbook.yaml          # main provisioning
```

### Destroy infrastructure
```bash
# Terraform/Multipass
cd terraform && terraform destroy -auto-approve
# Vagrant
vagrant destroy -f
```

## Application (app/)

Flask app with Redis counter. Deploys to web server, connects to redis at `redis://db1:6379` (hostname resolution via inventory). 
- `app/app.py` — Flask application
- `app/requirements.txt` — Flask==3.1.3, redis==4.5.4

## Key Files Summary

```
lab-ansible/
├── Vagrantfile                    # Vagrant VM definitions (Vagrant/Docker path)
├── README.md                      # Student setup docs
├── app/                           # Flask + Redis counter app
│   ├── app.py
│   └── requirements.txt
├── keys/                          # SSH key pair for lab
│   ├── create-keys.sh             # Generates id_rsa/id_rsa.pub if missing
│   ├── id_rsa
│   └── id_rsa.pub
├── playbooks/                     # Ansible playbooks and config
│   ├── ansible.cfg                # host_key_checking=False, ssh control master
│   ├── inventory                  # Dynamic IP addresses, [webservers]/[dbservers] groups
│   ├── playbook.yaml              # Main: apt upgrade → Apache (web) → Redis (db)
│   ├── prechecks.yaml             # Python prerequisite install
│   ├── python.yaml                # Dev environment on client (localhost)
│   ├── debugging.yaml             # Variable registration examples
│   └── playbook-example.yaml      # Illustrative LAMP stack
├── templates/
│   └── Vagrantfile.erb            # Vagrant template helper
└── terraform/                     # Terraform/Multipass provisioning
    ├── instances.tf               # 3 VM definitions with cloud-init
    ├── main.tf                    # SSH key data + inventory update null_resource
    ├── outputs.tf                 # Dynamic IP and name outputs
    ├── providers.tf               # multipass + local providers
    ├── scripts/update-inventory.sh  # Post-apply: inventory + /etc/hosts + SSH keys
    └── README.md                  # Terraform setup docs for students
```
