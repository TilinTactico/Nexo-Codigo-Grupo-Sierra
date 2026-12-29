variable "env" {
  description = "Sandbox aislado: dev-a, dev-b, dev-c o demo (ADR-01)."
  type        = string

  validation {
    condition     = contains(["dev-a", "dev-b", "dev-c", "demo"], var.env)
    error_message = "env debe ser dev-a, dev-b, dev-c o demo."
  }
}

variable "location" {
  description = "Region de Azure. northcentralus: permitida por la politica de la suscripcion y la de menor latencia (ADR-04)."
  type        = string
  default     = "northcentralus"
}

variable "vm_size" {
  description = "SKU de az-portal01. B1ms/B2s no estan disponibles en la suscripcion (ADR-04)."
  type        = string
  default     = "Standard_B2als_v2"
}

variable "admin_username" {
  description = "Usuario administrador de la VM (solo acceso por llave SSH)."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Ruta local a la llave publica SSH. Nunca la privada."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_allowed_cidr" {
  description = "CIDR con acceso SSH temporal (ej. 203.0.113.7/32) para el bootstrap con Ansible. null = sin regla SSH."
  type        = string
  default     = null
}

variable "dns_label" {
  description = "Etiqueta DNS publica. null = nexo-<env>. FQDN: <label>.<region>.cloudapp.azure.com"
  type        = string
  default     = null
}
