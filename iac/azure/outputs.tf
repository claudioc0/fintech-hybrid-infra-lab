output "resource_group_name" {
  description = "Nome do Resource Group provisionado"
  value       = azurerm_resource_group.main.name
}

output "vnet_name" {
  description = "Nome da VNet no Azure"
  value       = azurerm_virtual_network.main.name
}

output "vm_private_ip" {
  description = "IP Privado da VM Ubuntu acessível apenas via túnel VPN OPNsense"
  value       = azurerm_network_interface.vm_nic.private_ip_address
}

output "backup_storage_account" {
  description = "Nome da Storage Account criada para backups off-site"
  value       = azurerm_storage_account.backups.name
}

output "backup_container_name" {
  description = "Container privado de backups do PostgreSQL"
  value       = azurerm_storage_container.pg_backups.name
}
