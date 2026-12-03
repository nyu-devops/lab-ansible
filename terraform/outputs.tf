output "client_ip" {
  description = "IP address of the client (Ansible control node)"
  value       = multipass_instance.client.ipv4[0]
}

output "web_ip" {
  description = "IP address of the web server"
  value       = multipass_instance.web.ipv4[0]
}

output "db_ip" {
  description = "IP address of the database server"
  value       = multipass_instance.db.ipv4[0]
}

output "client_name" {
  description = "Name of the client instance"
  value       = multipass_instance.client.name
}

output "web_name" {
  description = "Name of the web instance"
  value       = multipass_instance.web.name
}

output "db_name" {
  description = "Name of the db instance"
  value       = multipass_instance.db.name
}
