output "resource_group" {
  value = azurerm_resource_group.this.name
}

output "public_ip" {
  value = azurerm_public_ip.this.ip_address
}

output "fqdn" {
  description = "Nombre publico del portal (Caddy + Let's Encrypt)."
  value       = azurerm_public_ip.this.fqdn
}

output "private_ip" {
  value = azurerm_network_interface.this.private_ip_address
}

output "storage_account" {
  description = "Cuenta de respaldos. La llave se obtiene con az, no se expone aqui."
  value       = azurerm_storage_account.backups.name
}

output "ssh_command" {
  value = "ssh ${var.admin_username}@${azurerm_public_ip.this.fqdn}"
}
