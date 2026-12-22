# ADR-02: Capa de Gestión de Configuración

* **ID:** ADR-02
* **Proyecto:** NEXO como Código — Grupo Sierra Verde Agroindustrial S.A. de C.V.
* **Estado:** Aprobado
* **Fecha:** 17 de diciembre de 2026
* **Responsable:** Jesus Onofre Rodriguez Cortes

## 1. Contexto

Una vez aprovisionadas las máquinas virtuales locales y la instancia en Azure, Grupo Sierra Verde debe configurar de forma automatizada, repetible y auditable un entorno heterogéneo compuesto por:

* **Nodos Linux (Debian 13 CLI y VM en Azure):** DNS autoritativo (`Bind9`), pilas de contenedores (`OpenLDAP`, `Keycloak`, `Roundcube`, `Zabbix 7.0`, `FastAPI + PostgreSQL + Caddy`), correo nativo (`Postfix`, `Dovecot`, `OpenDKIM`), almacenamiento (`mdadm` RAID 1, `Samba`, `NFS`), túnel `WireGuard`, rutas estáticas y tareas de respaldo.
* **Nodo Windows (Córdoba — `cor-win01`):** Windows Server 2025 con GUI, configurado con DNS interno hacia Xalapa, montaje SMB del NAS de Coatepec y agente de monitoreo Zabbix.

Las restricciones críticas del proyecto exigen: **idempotencia estricta** (dos ejecuciones consecutivas sin cambios ni errores), **cero secretos en el repositorio Git**, consumo mínimo de RAM en el host de demostración (16 GB totales) y compatibilidad con las laptops Windows de los integrantes B y C (donde Hyper-V/WSL2 está desactivado para preservar el rendimiento de VirtualBox).

## 2. Opciones consideradas

1. **Ansible (sin agentes, bajo esquema híbrido de control):** ejecución nativa desde el host Debian 13 (`host-xal`) para la demo completa, más una VM opcional mínima `ctl-ans01` (512 MB, `autostart: false`) para desarrollo desde Windows.
2. **Puppet / Chef (arquitectura cliente-servidor con agentes):** requiere un servidor maestro dedicado y agentes instalados en cada nodo Linux y Windows.
3. **SaltStack (`salt-master` / `salt-minion` o `salt-ssh`):** gestión remota orientada a eventos y estados declarativos.
4. **Scripts imperativos remotos (Bash vía SSH + PowerShell remoto):** aprovisionamiento manual mediante scripts encadenados.

## 3. Criterios de comparación

| Criterio | Ansible (Esquema híbrido) | Puppet / Chef | SaltStack | Scripts (Bash + PowerShell) |
| :--- | :--- | :--- | :--- | :--- |
| **Arquitectura y consumo de RAM** | **Sin agentes** (0 MB extra en nodos y 0 MB extra en demo sobre Debian 13) | Requiere servidor maestro (~2–4 GB RAM) y agentes en cada VM | Requiere *master* o *minions* (modo `salt-ssh` menos maduro en Windows) | Sin agentes |
| **Soporte híbrido Linux + Windows Server 2025** | **Alto** (SSH nativo para Linux; WinRM + `pywinrm` y colección `ansible.windows` para Windows) | Alto | Medio-Alto (mejor con agente que sin agente) | Medio (dos bases de código inconexas) |
| **Idempotencia** | **Alta** (módulos declarativos nativos y *handlers*) | Alta | Alta | **Baja** (debe programarse manualmente cada validación) |
| **Gestión de secretos integrada** | **Alta** (**Ansible Vault** nativo con cifrado AES256) | Media (requiere Hiera-eyaml o herramientas externas) | Media (Pillar + GPG) | **Baja** (alto riesgo de fugas en Git) |
| **Curva de aprendizaje y legibilidad (YAML)** | **Baja** (roles modulares por sede fáciles de auditar) | Alta (DSL propietario y certificados) | Media | Baja al inicio, inmanejable al crecer |

## 4. Decisión

Se adopta **Ansible** como única herramienta de gestión de configuración para todas las sedes (locales y en Azure), estructurada en roles modulares por servicio y operada bajo un **esquema híbrido de control**:

* **En el host de demostración (`host-xal`, Debian 13):** Ansible + `pywinrm` corre de forma nativa directamente sobre el sistema operativo anfitrión (0 MB adicionales de virtualización).
* **En las laptops Windows de los integrantes B y C:** el `Vagrantfile` define la VM mínima `ctl-ans01` (Debian 13 CLI, 512 MB RAM, `autostart: false`) con Ansible preinstalado, que se levanta únicamente bajo demanda (`vagrant up ctl-ans01 <sede>`) para ejecutar exactamente los mismos playbooks sin requerir WSL2 ni Hyper-V.

Respuestas explícitas a los requisitos de diseño:

* **¿Cómo configura Windows y Linux?**
  * **Nodos Linux (Debian 13 y Azure):** conexión vía **SSH** con autenticación por llave pública/privada y escalamiento de privilegios (`become: true`).
  * **Nodo Windows Server 2025 (`cor-win01`):** conexión vía **WinRM (puerto 5985, autenticación NTLM)** mediante la librería Python `pywinrm` en el nodo de control y las colecciones oficiales `ansible.windows` y `community.windows`.
* **¿Cómo garantiza idempotencia?**
  * Uso exclusivo de módulos declarativos (`ansible.builtin.apt`, `template`, `lineinfile`, `community.docker.docker_compose_v2`, `community.general.ldap_entry`, `ansible.windows.win_dns_client`, etc.) que verifican el estado deseado antes de aplicar cambios.
  * Uso de **handlers** para reiniciar servicios únicamente cuando una plantilla o configuración cambia realmente.
  * Prohibición de comandos imperativos (`shell` / `command`) salvo casos excepcionales protegidos con `creates` o `changed_when`. La idempotencia se valida ejecutando el playbook dos veces seguidas y comprobando `changed=0` y `failed=0` en la segunda corrida.
* **¿Cómo maneja secretos?**
  * Todas las credenciales y llaves privadas (llave privada DKIM de Coatepec, contraseñas de OpenLDAP, Keycloak, PostgreSQL, Zabbix, WinRM, llaves de WireGuard y credenciales de Azure Blob Storage) se almacenan cifradas con **Ansible Vault (AES256)** en archivos `ansible/group_vars/all/vault.yml`.
  * La contraseña maestra de Vault reside exclusivamente fuera del repositorio (por ejemplo, `~/.vault_pass` con permisos `0600`) y está bloqueada en `.gitignore`, garantizando cero secretos en texto plano en Git y su historial.

## 5. Consecuencias aceptadas

* **Ventajas obtenidas:**
  * Ahorro real de memoria RAM al no necesitar un servidor maestro de configuración ni agentes residentes en las VMs.
  * Un solo repositorio de roles e inventario compartido (`ansible/group_vars/all/usuarios.yml` alimenta tanto a OpenLDAP en Xalapa como a Postfix/Dovecot en Coatepec; `ansible/group_vars/all/main.yml` comparte la llave pública DKIM hacia Bind9).
  * Recuperación rápida y determinista en el simulacro de desastre: basta ejecutar el playbook o etiqueta de la sede afectada desde el `Makefile` para restaurar configuraciones dañadas o contenedores destruidos.
* **Compromisos y riesgos asumidos:**
  * La automatización de Windows Server 2025 por WinRM requiere validar tempranamente la *box* de Vagrant y las reglas de firewall/NTLM en la Fase 1.5 para evitar bloqueos en la Fase 2.
  * Al ser secuencial y sin agentes, el tiempo total de ejecución es mayor que en arquitecturas basadas en agentes; para una topología de 5 nodos este tiempo es completamente manejable y se optimiza con `pipelining = True` en `ansible.cfg`.
  * Todo el equipo debe custodiar la contraseña maestra de Ansible Vault por un canal seguro fuera de Git.

## 6. Fuentes consultadas

* Red Hat / Ansible Community. *Ansible Documentation — Setting up a Windows Host (WinRM)*. https://docs.ansible.com/ansible/latest/os_guide/windows_setup.html
* Red Hat / Ansible Community. *Ansible Documentation — Protecting Sensitive Data with Ansible Vault*. https://docs.ansible.com/ansible/latest/vault_guide/index.html
* Red Hat / Ansible Community. *Ansible Documentation — Best Practices & Idempotency*. https://docs.ansible.com/ansible/latest/tips_tricks/ansible_tips_tricks.html
* Python `pywinrm` Library Documentation. https://pypi.org/project/pywinrm/

**Firma del responsable:** Integrante A — Sede Xalapa (`xal-id01`)