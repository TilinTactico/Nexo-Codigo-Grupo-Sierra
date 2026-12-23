# Línea Base Consolidada — Fases 1.1, 1.2 y 1.3

**Universidad Veracruzana — FEI / LICIC — Administración Avanzada de Servicios**  
**Proyecto Integrador Final:** «NEXO como Código» — Grupo Sierra Verde Agroindustrial S.A. de C.V.

| Campo | Detalle |
| :--- | :--- |
| **Elaborado por** | Integrante A — Sede Xalapa (Corporativo) |
| **Destinatarios** | Integrante B (Coatepec) e Integrante C (Córdoba / Huatusco / Azure) |
| **Docente** | Dr. Juan Carlos Jiménez Márquez |
| **Estado** | **Fases 1.1, 1.2 y 1.3 Congeladas y Aprobadas** |
| **Fecha de congelación** | 22 de diciembre de 2026 |

---

## 1. Fase 1.1 — Preparación Operativa (VALIDADA)

### 1.1 Entorno físico, hipervisor y nube pública

| Componente | Definición acordada | Consideraciones operativas |
| :--- | :--- | :--- |
| **Host de demostración** | Lenovo LOQ (16 GB RAM, 2 discos de 500 GB) | Debian 13 + XFCE en disco dedicado de 500 GB. Swap optimizada con `zram` (`zstd`, 7.7 GB, prioridad 100) sobre partición NVMe de respaldo. |
| **Hipervisor local** | VirtualBox 7.1+ | Compatibilidad multiplataforma para los tres integrantes. En Debian 13 instalado desde repositorio oficial de Oracle + `linux-headers-amd64`, con `* 10.10.0.0/18` autorizado en `/etc/vbox/networks.conf`. |
| **Nube pública** | Azure for Students | Créditos educativos activos (saldo remanente verificado: 84.84 USD). Región validada: **`northcentralus`** (latencia 68 ms). Tamaño validado: **`Standard_B2als_v2`** (Gen2). |

### 1.2 Ficha maestra de convenciones

* **Dominio interno corporativo:** `sierraverde.test`
* **Bloque de direccionamiento:** `10.10.0.0/16`
* **Prefijos de host:** `xal-` (Xalapa), `coa-` (Coatepec), `cor-` (Córdoba), `hua-` (Huatusco), `ctl-` (Control opcional), `az-` (Azure).

### 1.3 Organización del equipo

| Rol | Sede del caso | Responsabilidad principal | Interlocutor |
| :--- | :--- | :--- | :--- |
| **Integrante A** | Xalapa (Corporativo) | Directorio (OpenLDAP), proveedor de identidad (Keycloak SSO), DNS interno (Bind9) y estructura base del repositorio. | Ing. Renata Solís |
| **Integrante B** | Coatepec | Correo electrónico (Postfix/Dovecot/OpenDKIM + Roundcube), almacenamiento RAID 1/NAS (Samba/NFS) y política de respaldos (NAS y Azure Blob Storage). | Sr. Iván Mendoza |
| **Integrante C** | Córdoba / Huatusco / Azure | Nodo Windows Server 2025 (WinRM), monitoreo Zabbix 7.0 + alertas, portal de trazabilidad en contenedor, Azure (OpenTofu + WireGuard) y pruebas de carga (`k6`). | Ing. Tomás Uribe / Sra. Paola Reyes |

**Condiciones obligatorias de aprobación:**
1. Único punto de entrada (`Makefile`) para crear, provisionar y destruir desde un entorno vacío.
2. Cero contraseñas, tokens, UUIDs de suscripción o llaves privadas en Git ni en su historial (secretos cifrados únicamente con Ansible Vault).
3. Destrucción por código de todos los recursos en Azure al cierre (`tofu destroy`) con evidencia verificable.
4. Prueba temprana de automatización del nodo Windows Server 2025 vía WinRM desde la Fase 2.

---

## 2. Fase 1.2 — Stack Tecnológico y Catálogo U1–U7 (VALIDADA)

### 2.1 Stack de automatización acordado (respaldado por los 4 ADR aprobados)

* **Aprovisionamiento (`docs/adr/adr_01_aprovisionamiento.md`):** Vagrant + VirtualBox (laboratorio local) y OpenTofu (`azurerm` para Azure, parametrizado con `var.env` para sandboxes aislados).
* **Configuración (`docs/adr/adr_02_configuracion.md`):** Ansible en esquema híbrido (nativo en el host Debian 13 del Integrante A para la demo completa, más VM opcional `ctl-ans01` de 512 MB con `autostart: false` para desarrollo desde Windows sin WSL2/Hyper-V) + Ansible Vault para secretos.
* **Contenedores (`docs/adr/adr_03_contenedores.md`):** Docker Engine + Docker Compose v2 gestionados de forma declarativa desde Ansible (`community.docker.docker_compose_v2`).
* **Nube Pública (`docs/adr/adr_04_nube_publica.md`):** Azure for Students en `northcentralus` con VM `Standard_B2als_v2` (Gen2) y Azure Blob Storage.

### 2.2 Catálogo de servicios por sede y estrategia de contenedores

Se contenedorizan **5 pilas de servicios** (superando el mínimo de 3 exigido por la Unidad 6) más 1 contenedor efímero para pruebas de carga. Permanecen nativos el DNS base, correo motor, RAID/NAS, agentes de monitoreo, WireGuard y Windows Server 2025.

| Sede / Rol | Unidad | Servicios y herramientas acordadas | Despliegue |
| :--- | :--- | :--- | :--- |
| **Xalapa (A)** | U5 / Base | **Bind9:** DNS autoritativo `sierraverde.test` y registros MX/SPF/DKIM/DMARC. | Nativo (Debian 13) |
| **Xalapa (A)** | U5 | **OpenLDAP:** OUs por sede y alta idempotente de usuarios vía `ansible/group_vars/all/usuarios.yml`. | Nativo (`systemd`) |
| **Xalapa (A)** | U5 | **Keycloak + PostgreSQL:** SSO federado con OpenLDAP, límite JVM (`-Xms256m -Xmx512m`) y volumen persistente respaldado. | Contenedores |
| **Coatepec (B)** | U3 | **Postfix + Dovecot + OpenDKIM** (nativos) + **Roundcube Webmail** (contenedor). | Híbrido (Motor nativo / Webmail contenedor) |
| **Coatepec (B)** | U4 | **`mdadm` (RAID 1)** sobre 2 discos virtuales de 5 GB + **Samba (SMB)** y **NFS** + `cron` de respaldos hacia RAID y Azure Blob Storage. | Nativo (Debian 13) |
| **Córdoba (C)** | U6 | **Windows Server 2025 (GUI):** cliente SMB del NAS, DNS hacia Xalapa y Zabbix Agent, automatizado vía WinRM (5985 NTLM). | Nativo (VM Windows) |
| **Huatusco (C)** | U1 | **Zabbix 7.0 (Server + Frontend + BD):** autoregistro de agentes, alertas vía correo U3 y segundo servicio conectado a SSO (Keycloak). | Contenedores |
| **Azure (C)** | U7 / U2 | **Portal de trazabilidad (FastAPI + PostgreSQL + Caddy HTTPS)** con Let's Encrypt en `*.cloudapp.azure.com`, túnel **WireGuard** sitio-a-nube y prueba de carga (**`k6`** en contenedor efímero). | Contenedores (WireGuard y agente nativos) |

---

## 3. Fase 1.3 — Plan de Direccionamiento y Arquitectura (CONGELADA)

### 3.1 Estrategia de red sobre `10.10.0.0/16` (sin VM router extra)

* **Laboratorio local VirtualBox (`10.10.0.0/18`, máscara `255.255.192.0`):** una sola red Host-Only con separación lógica por tercer octeto (`.10.x` Xalapa, `.20.x` Coatepec, `.30.x` Córdoba, `.40.x` Huatusco, `.50.x` Control). Todas las VMs mantienen `eth0` (NAT) únicamente para salida a internet/gestión Vagrant y usan `eth1` para tráfico corporativo.
* **Nube pública Azure VNet (`10.10.100.0/24`):** subred privada en Azure sin conflicto con el `/18` local.
* **Túnel VPN WireGuard (`10.10.200.0/24`):** conecta `az-portal01` (`10.10.200.1`) con `hua-mon01` (`10.10.200.2`), que opera como gateway hacia la nube (`ip_forward=1`). Las demás VMs locales agregan ruta estática `10.10.100.0/24 via 10.10.40.10`.

### 3.2 Inventario de nodos y presupuesto de RAM (10.5 GB en VMs / 5.5 GB libres en host)

| Hostname | Sede / Rol | SO | IP Fija | Recursos (vCPU / RAM / Discos) |
| :--- | :--- | :--- | :--- | :--- |
| `host-xal` | Host Demo (A) | Debian 13 + XFCE | `10.10.0.1` | Hardware físico (16 GB RAM total) |
| `xal-id01` | Xalapa (A) | Debian 13 CLI | `10.10.10.10` | 2 vCPU / 2.5 GB / Disco base |
| `coa-srv01` | Coatepec (B) | Debian 13 CLI | `10.10.20.10` | 2 vCPU / 2.0 GB / + 2 discos 5 GB (RAID 1) |
| `cor-win01` | Córdoba (C) | Windows Server 2025 GUI | `10.10.30.10` | 2 vCPU / 4.0 GB / Disco base |
| `hua-mon01` | Huatusco (C) | Debian 13 CLI | `10.10.40.10` (`10.10.200.2` WG) | 2 vCPU / 2.0 GB / Disco base |
| `ctl-ans01` | Control (B/C) | Debian 13 CLI | `10.10.50.10` | 1 vCPU / 0.5 GB (`autostart: false`) |
| `az-portal01` | Nube Azure (C) | Linux Gen2 (Debian/Ubuntu) | `10.10.100.10` (`10.10.200.1` WG) + Pública | VM Azure `Standard_B2als_v2` (2 vCPU / 4.0 GB) |

### 3.3 Contratos DNS (`sierraverde.test` en Bind9 `10.10.10.10`)

| Registro DNS | Tipo | Destino | Uso |
| :--- | :--- | :--- | :--- |
| `ns1`, `ldap`, `sso.sierraverde.test` | `A` | `10.10.10.10` | DNS autoritativo, OpenLDAP y Keycloak |
| `mail`, `webmail`, `nas.sierraverde.test` | `A` | `10.10.20.10` | SMTP/IMAP, Roundcube y NAS |
| `sierraverde.test` | `MX (10)` | `mail.sierraverde.test` | Enrutamiento de correo interno |
| `sierraverde.test`, `default._domainkey`, `_dmarc` | `TXT` | SPF / DKIM (B) / DMARC | Autenticación criptográfica U3 |
| `win.sierraverde.test` | `A` | `10.10.30.10` | Nodo Windows Server 2025 (Córdoba) |
| `monitor.sierraverde.test` | `A` | `10.10.40.10` | Tablero Zabbix y gateway WireGuard |
| `portal-int.sierraverde.test` | `A` | `10.10.100.10` | Acceso interno al portal/BD vía VPN |

### 3.4 Flujos críticos de integración

1. **Autenticación (SSO):** Portal en Azure (HTTPS) y Zabbix (`monitor.sierraverde.test`) autentican contra `sso.sierraverde.test` (Keycloak → OpenLDAP). El tráfico *backchannel* desde Azure cruza cifrado por WireGuard.
2. **Monitoreo y alertas:** Todos los agentes (incluidos Windows y Azure vía WireGuard) se autoregistran en `hua-mon01` (Zabbix), que envía alertas SMTP a `mail.sierraverde.test`.
3. **Almacenamiento y respaldos:** Clientes Linux (NFS) y `cor-win01` (SMB) montan el NAS sobre el RAID 1 de `coa-srv01`. El `cron` de `coa-srv01` respalda la BD de `az-portal01` (`pg_dump` vía WireGuard) hacia el RAID local y hacia Azure Blob Storage.
4. **Rendimiento (U2):** Contenedor efímero `k6` ejecuta pruebas de carga contra la URL pública HTTPS del portal mientras Zabbix registra CPU, RAM y latencia en tiempo real.

---

## 4. Acuerdos de Integración Cerrados (B y C)

Todos los puntos pendientes de la Fase 1.3 han sido validados y congelados por los integrantes B y C:

### Integrante B — Sede Coatepec (`coa-srv01`)
* [x] **Motor de correo (U3):** Postfix + Dovecot + OpenDKIM nativos en Debian 13 + Roundcube en contenedor (Docker Compose).
* [x] **Llave DKIM automatizada:** Llave privada cifrada en `ansible/group_vars/all/vault.yml` y llave pública declarada en `ansible/group_vars/all/main.yml` para publicación automática en Bind9 (`xal-id01`).
* [x] **Contrato de usuarios:** Reutilización de `ansible/group_vars/all/usuarios.yml` de Xalapa para la creación idempotente de buzones.
* [x] **Almacenamiento y nube (U4):** Confirmados IP `10.10.20.10`, 2 discos virtuales de 5 GB para RAID 1 (`mdadm`) y Azure Blob Storage en `northcentralus` como destino externo de respaldos.

### Integrante C — Sedes Córdoba / Huatusco y Nube Azure
* [x] **Portal de trazabilidad:** FastAPI (Authlib OIDC) + PostgreSQL + Caddy en contenedores (Docker Compose).
* [x] **HTTPS público:** Dominio `nexo-<env>.northcentralus.cloudapp.azure.com` con certificados TLS automáticos vía Caddy + Let's Encrypt.
* [x] **Conectividad sitio-a-nube:** Túnel WireGuard (`10.10.200.0/24`) con `hua-mon01` (`10.10.200.2`) como gateway local.
* [x] **Monitoreo y carga:** Zabbix 7.0 en contenedores como segundo servicio conectado a SSO (Keycloak) y `k6` en contenedor efímero para pruebas de carga (U2).
* [x] **Nodo Windows:** Windows Server 2025 con GUI automatizado por Ansible vía WinRM (puerto 5985, autenticación NTLM).