locals {
  dns_label = coalesce(var.dns_label, "nexo-${var.env}")

  tags = {
    proyecto   = "nexo-como-codigo"
    env        = var.env
    gestionado = "opentofu"
  }
}

# ── Resource Group por sandbox: tofu destroy elimina todo lo facturable ──
resource "azurerm_resource_group" "this" {
  name     = "rg-nexo-${var.env}"
  location = var.location
  tags     = local.tags
}

# ── Red: VNet y subred 10.10.100.0/24 (Linea Base) ──
resource "azurerm_virtual_network" "this" {
  name                = "vnet-nexo-${var.env}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = ["10.10.100.0/24"]
  tags                = local.tags
}

resource "azurerm_subnet" "portal" {
  name                 = "snet-portal"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.10.100.0/24"]
}

# ── NSG: UDP 51820 (WireGuard), TCP 80/443 (Caddy + Let's Encrypt) ──
resource "azurerm_network_security_group" "this" {
  name                = "nsg-nexo-${var.env}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  security_rule {
    name                       = "allow-wireguard"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_range     = "51820"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-http"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-https"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # SSH solo si se define ssh_allowed_cidr (bootstrap con Ansible).
  # Cerrar despues de levantar WireGuard.
  dynamic "security_rule" {
    for_each = var.ssh_allowed_cidr == null ? [] : [var.ssh_allowed_cidr]
    content {
      name                       = "allow-ssh-bootstrap"
      priority                   = 130
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "22"
      source_address_prefix      = security_rule.value
      destination_address_prefix = "*"
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "portal" {
  subnet_id                 = azurerm_subnet.portal.id
  network_security_group_id = azurerm_network_security_group.this.id
}

# ── IP publica estatica (Standard) + FQDN <label>.<region>.cloudapp.azure.com ──
resource "azurerm_public_ip" "this" {
  name                = "pip-az-portal01-${var.env}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = "Static"
  sku                 = "Standard"
  domain_name_label   = local.dns_label
  tags                = local.tags
}

resource "azurerm_network_interface" "this" {
  name                = "nic-az-portal01-${var.env}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = azurerm_subnet.portal.id
    private_ip_address_allocation = "Static"
    private_ip_address            = "10.10.100.10"
    public_ip_address_id          = azurerm_public_ip.this.id
  }
}

# ── VM az-portal01: Debian 13 Gen2, disco Standard SSD (no Premium) ──
resource "azurerm_linux_virtual_machine" "portal" {
  name                  = "az-portal01"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  size                  = var.vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.this.id]
  tags                  = local.tags

  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Debian"
    offer     = "debian-13"
    sku       = "13-gen2"
    version   = "latest"
  }
}

# ── Blob Storage para respaldos de Coatepec (LRS, privado) ──
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_storage_account" "backups" {
  name                            = "stnexo${replace(var.env, "-", "")}${random_string.suffix.result}"
  location                        = azurerm_resource_group.this.location
  resource_group_name             = azurerm_resource_group.this.name
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_storage_container" "backups" {
  name                  = "respaldos"
  storage_account_name  = azurerm_storage_account.backups.name
  container_access_type = "private"
}
