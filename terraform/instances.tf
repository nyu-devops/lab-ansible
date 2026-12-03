###############################################################
# Client VM - Ansible control node
###############################################################
resource "multipass_instance" "client" {
  name     = "client"
  image    = "lts"
  cpus     = 2
  memory   = "1G"
  disk     = "10G"

  cloud_init = <<-EOF
    #cloud-config
    hostname: client
    fqdn: client
    users:
      - name: ubuntu
        ssh_authorized_keys:
          - ${local.ssh_public_key}
        sudo: ['ALL=(ALL) NOPASSWD:ALL']
        shell: /bin/bash

    package_update: true
    package_upgrade: false

    packages:
      - ansible
      - sshpass
      - tree

    runcmd:
      - echo '192.168.56.20   web1' >> /etc/hosts
      - echo '192.168.56.30   db1' >> /etc/hosts
      - echo '192.168.56.40   client' >> /etc/hosts

    ssh_pwauth: false
    disable_root: false
  EOF

  mounts {
    host_path     = var.repo_root
    instance_path = "/vagrant"
  }
}

###############################################################
# Web VM - Web server
###############################################################
resource "multipass_instance" "web" {
  name     = "web"
  image    = "lts"
  cpus     = 1
  memory   = "1G"
  disk     = "10G"

  cloud_init = <<-EOF
    #cloud-config
    hostname: web
    fqdn: web
    users:
      - name: ubuntu
        ssh_authorized_keys:
          - ${local.ssh_public_key}
        sudo: ['ALL=(ALL) NOPASSWD:ALL']
        shell: /bin/bash

    ssh_pwauth: false
    disable_root: false
  EOF
}

###############################################################
# DB VM - Database server
###############################################################
resource "multipass_instance" "db" {
  name     = "db"
  image    = "lts"
  cpus     = 1
  memory   = "1G"
  disk     = "10G"

  cloud_init = <<-EOF
    #cloud-config
    hostname: db
    fqdn: db
    users:
      - name: ubuntu
        ssh_authorized_keys:
          - ${local.ssh_public_key}
        sudo: ['ALL=(ALL) NOPASSWD:ALL']
        shell: /bin/bash

    ssh_pwauth: false
    disable_root: false
  EOF
}
