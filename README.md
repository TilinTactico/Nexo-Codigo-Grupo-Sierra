# NEXO como Código — Grupo Sierra Verde Agroindustrial

Infraestructura híbrida como código (laboratorio local VirtualBox + Azure for Students) para las sedes Xalapa, Coatepec, Córdoba y Huatusco bajo el dominio interno `sierraverde.test`.

## Arquitectura general

```mermaid
flowchart TB
    subgraph CTRL["Plano de Control (IaC)"]
        HOST["Host Linux (Debian 13)<br/>o ctl-ans01 · 10.10.50.10<br/>Vagrant · Ansible · OpenTofu"]
    end

    subgraph LOCAL["Laboratorio Local — VirtualBox Host-Only (10.10.0.0/18)"]
        XAL["xal-id01 · Xalapa<br/>10.10.10.10<br/>Bind9 · OpenLDAP · Keycloak"]
        COA["coa-srv01 · Coatepec<br/>10.10.20.10<br/>Correo · RAID 1 · Samba/NFS"]
        COR["cor-win01 · Córdoba<br/>10.10.30.10<br/>Windows Server 2025 (WinRM)"]
        HUA["hua-mon01 · Huatusco<br/>10.10.40.10<br/>Zabbix · WireGuard (10.10.200.2)"]
    end

    subgraph AZURE["Azure for Students (northcentralus)"]
        AZ["Portal Nube · Standard_B2als_v2<br/>10.10.100.10<br/>WireGuard (10.10.200.1)"]
    end

    HOST -->|"SSH (Linux) / WinRM (Windows)"| LOCAL
    HOST -->|"OpenTofu"| AZURE

    COA -->|"DNS · LDAP"| XAL
    COR -->|"DNS · SSO"| XAL
    HUA -->|"Monitoreo Zabbix"| XAL
    HUA -->|"Monitoreo Zabbix"| COA
    HUA -->|"Monitoreo Zabbix"| COR
    HUA <-->|"Túnel WireGuard"| AZ
```

| Nodo | Sede / Función | IP | SO / Plataforma | Estado en `main` |
| :--- | :--- | :--- | :--- | :--- |
| `xal-id01` | Xalapa (DNS, OpenLDAP, Keycloak) | `10.10.10.10` | Debian 13 (VirtualBox) | Base y SSH/Ansible validados |
| `ctl-ans01` | Nodo de control opcional (Windows) | `10.10.50.10` | Debian 13 (`autostart: false`) | Disponible en `Vagrantfile` |
| `coa-srv01` | Coatepec (Correo, RAID 1, NAS) | `10.10.20.10` | Debian 13 (VirtualBox) | En desarrollo |
| `cor-win01` | Córdoba (Operación Windows) | `10.10.30.10` | Windows Server 2025 | En desarrollo |
| `hua-mon01` | Huatusco (Zabbix + WireGuard) | `10.10.40.10` | Debian 13 (VirtualBox) | En desarrollo |
| `azure_portal` | Portal nube + WireGuard (`10.10.200.1`) | `10.10.100.10` | Azure (`northcentralus`) | En desarrollo |

## Prerrequisitos del host

- **VirtualBox 7.1+**, **Vagrant**, **OpenTofu**, **Ansible** (`python3-winrm`, `python3-requests-ntlm`) y **Azure CLI**.
- **En hosts Windows:** usar el nodo `ctl-ans01` (`vagrant up ctl-ans01`) para ejecutar Ansible sin problemas de compatibilidad ni permisos SSH.
- **En hosts Linux (obligatorio):** autorizar el rango Host-Only antes del primer despliegue:
  ```bash
  sudo mkdir -p /etc/vbox
  echo "* 10.10.0.0/18" | sudo tee /etc/vbox/networks.conf
  ```
- Copiar `.env.example` a `.env` y llenar tus variables locales (nunca versionar `.env`, `.tfstate` ni llaves privadas).

## Estructura del repositorio

```text
nexo-como-codigo/
├── .env.example                            # Plantilla de variables locales (copiar a .env, nunca versionar)
├── .gitignore                              # Blindaje contra secretos (.env, .vagrant/, *.tfstate, *.key, *.pem)
├── README.md                               # Documentación principal y mapa del proyecto
├── docs/
│   ├── Linea_Base.md                       # Línea base consolidada y congelada (Fases 1.1 a 1.3)
│   ├── guia_arranque_fase2_equipo.md       # Guía de clonación y despliegue en paralelo para el equipo
│   └── adr/                                # Decisiones de Arquitectura (ADR-01 a ADR-04)
├── vagrant/
│   └── Vagrantfile                         # VMs locales en 10.10.0.0/18 (xal-id01 y ctl-ans01 opcional)
├── opentofu/                               # Recursos en Azure (northcentralus, Standard_B2als_v2, sandboxes var.env)
└── ansible/
    ├── ansible.cfg                         # Configuración global (salida YAML, pipelining, ControlMaster)
    ├── inventory/
    │   └── hosts.yml                       # Inventario YAML agrupado por sede
    ├── group_vars/
    │   └── all/
    │       ├── main.yml                    # Dominio sierraverde.test, mapa nexo_ips y contrato DNS ↔ Correo
    │       ├── usuarios.yml                # OUs por sede y catálogo declarativo de cuentas (sin contraseñas)
    │       └── vault.yml                   # Secretos cifrados con Ansible Vault AES256 (en integración)
    └── roles/                              # Roles modulares por sede y servicio (en desarrollo)
```

## Uso rápido

Requiere `.vault_pass` en la raíz, `.env` con las credenciales de Azure y una llave SSH en `~/.ssh/id_ed25519_azure`.

```bash
make check-host
make all ENV=dev-c                        # crear y configurar todo
make verify ENV=dev-c
make k6 ENV=dev-c
make destroy ENV=dev-c                    # borra también los datos y respaldos en Azure
```

En la demo: `make all ENV=demo ACME_STAGING=false`.
