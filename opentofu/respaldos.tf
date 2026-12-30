# Credenciales de Blob Storage para los respaldos de Coatepec (Integrante B).
# SAS de cuenta limitado a Blob, solo lectura/escritura/listado/creación (sin borrado),
# válido 30 días. Se regenera en cada apply; nunca se guarda en Git.
data "azurerm_storage_account_sas" "respaldos" {
  connection_string = azurerm_storage_account.backups.primary_connection_string
  https_only        = true

  resource_types {
    service   = false
    container = true
    object    = true
  }

  services {
    blob  = true
    queue = false
    table = false
    file  = false
  }

  start  = timeadd(timestamp(), "-1h")
  expiry = timeadd(timestamp(), "720h")

  permissions {
    read    = true
    write   = true
    delete  = false
    list    = true
    add     = true
    create  = true
    update  = false
    process = false
    tag     = false
    filter  = false
  }
}

output "blob_account" {
  value = azurerm_storage_account.backups.name
}

output "blob_container" {
  value = azurerm_storage_container.backups.name
}

output "blob_sas" {
  description = "SAS de Blob para respaldos. Sensible: usar scripts/exportar-blob.sh."
  value       = data.azurerm_storage_account_sas.respaldos.sas
  sensitive   = true
}
