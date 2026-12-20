terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.110"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  common_tags = {
    Environment = "Hybrid-Production-Lab"
    ManagedBy   = "Terraform"
    Owner       = "Infra-e-Seguranca"
    Compliance  = "LGPD-CIS"
  }
}

# Sufixo aleatório para garantir nome globalmente único na Storage Account
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

# 1. Resource Group
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-brazilsouth"
  location = var.location
  tags     = local.common_tags
}

# 2. Rede Virtual (VNet) e Sub-redes Segmentadas
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}"
  address_space       = ["10.20.0.0/16"]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

resource "azurerm_subnet" "app_linux" {
  name                 = "snet-app-linux"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.20.10.0/24"]
}

resource "azurerm_subnet" "data_private" {
  name                 = "snet-data-private"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.20.20.0/24"]
}

# 3. Network Security Groups (SSH apenas para os admins de Infra na VPN; parceiros ficam de fora)
resource "azurerm_network_security_group" "app_nsg" {
  name                = "nsg-${var.project_name}-app"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  security_rule {
    name                       = "Allow-SSH-From-OPNsense-VPN"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefixes    = var.admin_ssh_cidrs
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-HTTPS-Internal"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefixes    = var.internal_https_cidrs
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound-Explicit"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "app_nsg_assoc" {
  subnet_id                 = azurerm_subnet.app_linux.id
  network_security_group_id = azurerm_network_security_group.app_nsg.id
}

resource "azurerm_network_security_group" "data_nsg" {
  name                = "nsg-${var.project_name}-data"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  security_rule {
    name                       = "Allow-PostgreSQL-From-App-Subnet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5432"
    source_address_prefix      = azurerm_subnet.app_linux.address_prefixes[0]
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound-Explicit"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "data_nsg_assoc" {
  subnet_id                 = azurerm_subnet.data_private.id
  network_security_group_id = azurerm_network_security_group.data_nsg.id
}

# 4. VM Linux Ubuntu LTS (Econômica Standard_B1s, sem IP público, autenticação apenas por chave SSH)
resource "azurerm_network_interface" "vm_nic" {
  name                = "nic-${var.project_name}-app01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.app_linux.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "app_vm" {
  name                            = "vm-${var.project_name}-app01"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  size                            = "Standard_B1s"
  admin_username                  = var.admin_username
  disable_password_authentication = true
  tags                            = local.common_tags

  network_interface_ids = [
    azurerm_network_interface.vm_nic.id,
  ]

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
}

# 5. Storage Account Segura para Backup Off-site do PostgreSQL (TLS 1.2 + Retenção Automática)
resource "azurerm_storage_account" "backups" {
  name                            = "st${var.project_name}bkp${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true
  tags                            = local.common_tags

  blob_properties {
    delete_retention_policy {
      days = 14 # Proteção contra exclusão acidental / ransomware (Soft Delete)
    }
  }
}

resource "azurerm_storage_container" "pg_backups" {
  name                  = "postgresql-offsite-backups"
  storage_account_name  = azurerm_storage_account.backups.name
  container_access_type = "private"
}

# Permite o upload com "az storage blob upload --auth-mode login".
# Criar esta atribuição exige papel Owner ou User Access Administrator.
data "azurerm_client_config" "current" {}

resource "azurerm_role_assignment" "backup_uploader" {
  scope                = azurerm_storage_account.backups.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = coalesce(var.backup_uploader_object_id, data.azurerm_client_config.current.object_id)
}

# Ciclo de vida: Cool após 7 dias e exclusão após 37, respeitando os 30 dias mínimos da camada Cool
resource "azurerm_storage_management_policy" "backup_lifecycle" {
  storage_account_id = azurerm_storage_account.backups.id

  rule {
    name    = "otimizacao-custo-backups-pg"
    enabled = true
    filters {
      prefix_match = ["postgresql-offsite-backups/"]
      blob_types   = ["blockBlob"]
    }
    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than = 7
        delete_after_days_since_modification_greater_than       = 37
      }
    }
  }
}

# 6. FinOps: Monitoramento de Custos e Alertas de Orçamento (80% Realizado e 100% Previsto)
resource "azurerm_consumption_budget_resource_group" "monthly_cost_guard" {
  name              = "budget-${var.project_name}-mensal"
  resource_group_id = azurerm_resource_group.main.id
  amount            = var.monthly_budget_brl
  time_grain        = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  notification {
    enabled        = true
    threshold      = 80.0
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = [var.budget_alert_email]
  }

  notification {
    enabled        = true
    threshold      = 100.0
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = [var.budget_alert_email]
  }
}
