# ADR-01: Capa de Aprovisionamiento de Infraestructura

* **ID:** ADR-01
* **Proyecto:** NEXO como Código — Grupo Sierra Verde Agroindustrial S.A. de C.V.
* **Estado:** Aprobado
* **Fecha:** 17 de diciembre de 2026
* **Responsable:** Jesus Onofre Rodriguez Cortes

## 1. Contexto

Grupo Sierra Verde requiere aprovisionar y destruir por código una infraestructura híbrida compuesta por:

* **Laboratorio local (VirtualBox sobre host Debian 13 con 16 GB de RAM):** cuatro sedes operativas (`xal-id01`, `coa-srv01`, `cor-win01` con Windows Server 2025 GUI y `hua-mon01`), red Host-Only en `10.10.0.0/18`, dos discos virtuales adicionales de 5 GB para el arreglo RAID 1 en Coatepec y una VM opcional `ctl-ans01` (`autostart: false`) para que los integrantes B y C desarrollen desde Windows sin WSL2.
* **Nube pública (Azure for Students):** red virtual (`10.10.100.0/24`), grupo de seguridad de red (NSG con UDP 51820 y HTTPS), máquina virtual Linux (`az-portal01`) y almacenamiento de objetos (Azure Blob Storage) para respaldos externos.

La herramienta o combinación elegida debe garantizar reconstrucción repetible desde un entorno vacío, pruebas independientes en Azure por parte de los tres integrantes sin conflictos, destrucción completa en la nube para evitar consumo residual de créditos, manejo seguro de archivos de estado fuera de Git y operación bajo un único punto de entrada (`Makefile`).

## 2. Opciones consideradas

1. **Vagrant (VirtualBox) + OpenTofu (`azurerm`) — *Enfoque híbrido especializado*:** Vagrant aprovisiona las VMs locales en VirtualBox y OpenTofu gestiona toda la infraestructura en Azure.
2. **Vagrant (VirtualBox) + Terraform (HashiCorp):** misma arquitectura híbrida, utilizando Terraform en lugar de OpenTofu para Azure.
3. **OpenTofu unificado (proveedor comunitario de VirtualBox + `azurerm`):** una sola herramienta de IaC tanto para el laboratorio local como para Azure.
4. **Scripts imperativos (`VBoxManage` + Azure CLI en Bash):** creación y destrucción mediante scripts secuenciales escritos a medida.

## 3. Criterios de comparación

| Criterio | Vagrant + OpenTofu | Vagrant + Terraform | OpenTofu unificado (VBox + Azure) | Scripts (`VBoxManage` + `az cli`) |
| :--- | :--- | :--- | :--- | :--- |
| **Paradigma** | Declarativo en ambas capas | Declarativo en ambas capas | Declarativo puro | Imperativo |
| **Madurez con VirtualBox (discos RAID, Host-Only, WinRM)** | **Alta** (soporte nativo para múltiples discos, WinRM y `autostart: false`) | **Alta** | **Baja** (proveedores comunitarios sin mantenimiento activo y fallos con Windows/discos) | Media (requiere programar manualmente cada validación) |
| **Soporte Azure y detección de deriva** | **Alta** (grafo de dependencias, `plan` y `destroy` deterministas) | **Alta** | **Alta** | Baja (propenso a dejar recursos huérfanos en Azure) |
| **Idempotencia y gestión de estado** | **Alta** (estado administrado por herramienta) | **Alta** | Media (frágil en el lado local) | **Baja** (lógica condicional manual y frágil) |
| **Licenciamiento** | **MPL-2.0** (OpenTofu bajo Linux Foundation, 100% open source) | BSL 1.1 (licencia restrictiva de HashiCorp) | MPL-2.0 | Open source / nativo |
| **Compatibilidad multiplataforma (Debian 13 + Windows B/C)** | **Alta** (ambos corren nativos en Linux y Windows sin WSL2) | **Alta** | Media | Baja (Bash en Windows exige capas extra) |

## 4. Decisión

Se adopta **Vagrant + VirtualBox** para el aprovisionamiento del laboratorio local y **OpenTofu** (proveedor `azurerm`) para el aprovisionamiento en **Azure for Students**, integrados secuencialmente desde un `Makefile` único en la raíz del repositorio (`make up` / `make destroy`).

* **¿Declarativo o imperativo?** Es **declarativo** en ambos entornos. El `Vagrantfile` declara la topología local (hostnames, IPs fijas en `10.10.0.0/18`, asignación de RAM/vCPU, discos adicionales de 5 GB para `coa-srv01` y arranque bajo demanda de `ctl-ans01`), mientras los archivos `.tf` de OpenTofu declaran la VNet, NSG, IP pública/FQDN, VM y cuenta de almacenamiento en Azure. El `Makefile` únicamente coordina el orden de invocación sin lógica imperativa de aprovisionamiento.
* **¿Dónde vive el estado?** Ningún archivo de estado se guarda ni se versiona en Git (`.vagrant/`, `.terraform/`, `*.tfstate` y `*.tfstate.backup` quedan bloqueados en `.gitignore` desde el primer commit):
  * **Estado de Vagrant (`.vagrant/`):** vive localmente en cada equipo, ya que describe máquinas efímeras del hipervisor local.
  * **Estado de OpenTofu (`terraform.tfstate`) + estrategia de sandboxes aislados (`var.env`):** el estado vive en disco local **excluido de Git**. Para permitir que los integrantes A, B y C prueben la infraestructura de Azure desde sus propias laptops sin pisarse ni corromper un estado compartido, todos los recursos en OpenTofu se parametrizan mediante la variable `env` (definida en el archivo local `terraform.tfvars` ignorado por Git):
    * **Pruebas individuales:** cada integrante usa su propio prefijo (`dev-a`, `dev-b`, `dev-c`), lo que aísla automáticamente el Resource Group (`rg-nexo-<env>`), el FQDN público (`nexo-<env>.<región>.cloudapp.azure.com`) y el nombre único del Storage Account, pudiendo desplegar en su propia suscripción de Azure for Students o en un grupo aislado y destruir al terminar.
    * **Despliegue oficial de defensa (`demo`):** se opera exclusivamente desde el host de demostración (`host-xal`) con respaldo local del `.tfstate` fuera del repositorio. Se descarta un backend remoto en Azure Storage porque obligaría a mantener una cuenta de almacenamiento permanente fuera del ciclo de `tofu destroy`, complicando la evidencia de destrucción total al cierre del proyecto.
* **¿Sirve para el laboratorio y para la nube?** No se fuerza una sola herramienta en ambos dominios: **Vagrant** resuelve con madurez el laboratorio local en VirtualBox (incluyendo Windows Server 2025 por WinRM y discos virtuales de bloque para `mdadm`), mientras **OpenTofu** garantiza aprovisionamiento declarativo, detección de deriva y destrucción verificable en Azure.

## 5. Consecuencias aceptadas

* **Ventajas obtenidas:**
  * Uso de la herramienta más madura para cada entorno sin depender de proveedores experimentales de VirtualBox.
  * Compatibilidad total con ecosistemas de Terraform (`azurerm`) bajo licencia abierta **MPL-2.0** (OpenTofu).
  * Los tres integrantes pueden probar despliegues reales en Azure de forma independiente mediante `var.env` sin conflictos de estado.
  * Destrucción rápida, limpia y comprobable de todos los recursos facturables en Azure mediante `tofu destroy`, sin recursos huérfanos de backend remoto.
  * Los integrantes B y C pueden ejecutar `vagrant up` de su propia sede de forma nativa en Windows sin habilitar Hyper-V ni WSL2.
* **Compromisos y riesgos asumidos:**
  * Existen dos definiciones de infraestructura (`vagrant/Vagrantfile` y `opentofu/`) que deben mantenerse sincronizadas respecto al plan de direccionamiento (`10.10.0.0/16`) y parámetros de WireGuard.
  * Cada integrante es responsable de ejecutar `tofu destroy` sobre su sandbox `dev-*` al concluir sus pruebas para no agotar créditos educativos; el entorno oficial `demo` debe operarse únicamente desde `host-xal`.
  * En hosts Linux, VirtualBox exige declarar previamente `* 10.10.0.0/18` en `/etc/vbox/networks.conf` (documentado como prerrequisito en el `README`).

## 6. Fuentes consultadas

* OpenTofu Project (Linux Foundation). *OpenTofu Documentation — State, Variables and AzureRM Provider*. https://opentofu.org/docs/
* OpenTofu Project. *OpenTofu Manifesto (MPL-2.0 Licensing)*. https://opentofu.org/manifesto/
* HashiCorp. *Vagrant Documentation — VirtualBox Provider & Multi-Machine Environments*. https://developer.hashicorp.com/vagrant/docs
* Oracle. *VirtualBox User Manual — Host-Only Networking (`/etc/vbox/networks.conf`)*. https://www.virtualbox.org/manual/
* Microsoft Learn. *Azure Provider for Terraform / OpenTofu (`azurerm`)*. https://learn.microsoft.com/azure/developer/terraform/

**Firma del responsable:** Integrante A — Sede Xalapa (`xal-id01`)