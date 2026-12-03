# Read existing SSH keys from the repo's keys/ directory
data "local_sensitive_file" "existing_pub_key" {
  filename = "${path.module}/../keys/id_rsa.pub"
}

data "local_sensitive_file" "existing_priv_key" {
  filename = "${path.module}/../keys/id_rsa"
}

locals {
  ssh_public_key = data.local_sensitive_file.existing_pub_key.content
  ssh_private_key = data.local_sensitive_file.existing_priv_key.content
}
