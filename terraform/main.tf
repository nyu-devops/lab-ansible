# Read existing SSH keys from the repo's keys/ directory
data "local_sensitive_file" "existing_pub_key" {
  filename = "${path.module}/../keys/id_rsa.pub"
}

data "local_sensitive_file" "existing_priv_key" {
  filename = "${path.module}/../keys/id_rsa"
}

locals {
  ssh_public_key = chomp(data.local_sensitive_file.existing_pub_key.content)
  ssh_private_key = chomp(data.local_sensitive_file.existing_priv_key.content)
}

# Update playbooks/inventory with dynamic IPs after VMs are created
resource "null_resource" "update_inventory" {
  triggers = {
    client_ip = multipass_instance.client.ipv4[0]
    web_ip    = multipass_instance.web.ipv4[0]
    db_ip     = multipass_instance.db.ipv4[0]
  }

  provisioner "local-exec" {
    command = <<-EOT
      cd ${path.module}
      bash scripts/update-inventory.sh
    EOT
  }

  depends_on = [multipass_instance.client, multipass_instance.web, multipass_instance.db]
}
