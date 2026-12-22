# NEXO como Código — Grupo Sierra Verde Agroindustrial

Infraestructura híbrida como código (laboratorio local VirtualBox + Azure for Students) para las sedes Xalapa, Coatepec, Córdoba y Huatusco.

## Prerrequisitos del host

- **VirtualBox 7.1+**, **Vagrant**, **OpenTofu**, **Ansible** (`python3-winrm`, `python3-requests-ntlm`) y **Azure CLI**.
- **En hosts Linux (obligatorio):** autorizar el rango Host-Only antes del primer despliegue:
  ```bash
  sudo mkdir -p /etc/vbox
  echo "* 10.10.0.0/18" | sudo tee /etc/vbox/networks.conf
  ```
- Copiar `.env.example` a `.env` y llenar tus variables locales (nunca versionar `.env`, `.tfstate` ni llaves privadas).

## Estructura del repositorio

- `docs/` — Línea base consolidada, diagramas y los 4 ADR (`docs/adr/`).
- `vagrant/` — Definición de VMs locales (`10.10.0.0/18`).
- `opentofu/` — Recursos en Azure (`northcentralus`, `Standard_B2als_v2`, sandboxes por `var.env`).
- `ansible/` — Inventario, variables compartidas (`usuarios.yml`), playbooks y roles por sede.

## Uso rápido

```bash
make check-host
make up ENV=dev-a
make provision
make destroy ENV=dev-a
```
