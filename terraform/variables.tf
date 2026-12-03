variable "ssh_public_key_path" {
  description = "Path to the SSH public key to inject into all instances"
  type        = string
  default     = "../keys/id_rsa.pub"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key for authentication"
  type        = string
  default     = "../keys/id_rsa"
}

variable "repo_root" {
  description = "Root directory of the lab repo (for mounting and key generation)"
  type        = string
  default     = ".."
}
