# ADR-03: Capa de Contenedores

* **ID:** ADR-03
* **Proyecto:** NEXO como Código — Grupo Sierra Verde Agroindustrial S.A. de C.V.
* **Estado:** Aprobado
* **Fecha:** 19 de diciembre de 2026
* **Responsables:** Yazmin Rodriguez Salazar / Khristian Pommier Gomez

## 1. Contexto

La Unidad 6 del proyecto exige contenedorizar **al menos tres servicios** de la infraestructura de Grupo Sierra Verde y administrarlos de forma declarativa. La arquitectura abarca cuatro sedes locales en VirtualBox (con un presupuesto total de 16 GB de RAM en el host `host-xal`) y una instancia pública en Azure (`az-portal01`).

Además del despliegue inicial idempotente, el simulacro de desastre de la defensa final puede incluir la destrucción deliberada de un contenedor crítico (como el proveedor de identidad o el portal en la nube), por lo que la solución de contenedores debe permitir reconstrucción en segundos, persistencia controlada de datos, límites explícitos de memoria RAM por servicio y gestión directa desde Ansible.

## 2. Opciones consideradas

1. **Docker Engine + Docker Compose v2 (gestionado vía Ansible `community.docker`):** despliegue declarativo por sede mediante archivos `docker-compose.yml` versionados y plantillas Jinja2.
2. **Podman + `podman-compose` / Quadlets (`systemd`):** motor sin demonio (*daemonless*) y orientado a ejecución *rootless*.
3. **Kubernetes ligero (`k3s`):** clúster orquestado distribuido sobre las VMs de Debian 13.
4. **Instalación 100% nativa en el SO:** descartada por incumplir el requisito mínimo de 3 servicios en contenedores de la Unidad 6.

## 3. Criterios de comparación

| Criterio | Docker + Docker Compose v2 | Podman + Quadlets | k3s (Kubernetes ligero) |
| :--- | :--- | :--- | :--- |
| **Consumo de RAM (overhead)** | **Bajo** (comparte kernel Linux; demonio ligero) | **Muy bajo** (*daemonless*) | **Alto** (plano de control, `etcd`/SQLite y `kubelet` consumen ~500–800 MB por nodo) |
| **Integración declarativa con Ansible** | **Alta** (colección madura `community.docker.docker_compose_v2`) | Media (módulos en evolución; mayor fricción con redes compuestas) | Media (requiere manifiestos extra, Helm y gestión de `kubeconfig`) |
| **Soporte oficial de imágenes del stack** | **Alto** (Keycloak, Zabbix 7.0, Roundcube, Caddy y FastAPI proveen archivos Compose oficiales) | Alto (compatible con OCI, pero requiere ajustes en volúmenes y SELinux/permisos) | Alto (pero sobredimensionado para 1 nodo por sede) |
| **Tiempo de recuperación (RTO) en simulacro** | **Muy bajo** (segundos con `docker compose up -d` y volúmenes persistentes) | Bajo | Medio (reprogramación de pods y dependencia del plano de control) |
| **Curva de aprendizaje para el equipo (A, B y C)** | **Baja** (estándar conocido por todo el equipo) | Media | Alta (complejidad innecesaria para esta escala) |

## 4. Decisión

Se adopta **Docker Engine + Docker Compose v2** desplegado y mantenido de forma idempotente desde **Ansible** (`community.docker.docker_compose_v2`), fijando límites de memoria (`mem_limit` / `deploy.resources.limits`) y volúmenes persistentes en cada servicio.

### ¿Qué servicios se contenedorizan y cuáles no, y por qué?

Se contenedorizan **5 pilas de servicios** (superando el mínimo de 3 exigido por la Unidad 6) más 1 herramienta efímera, siguiendo la regla de **contenedorizar aplicaciones con dependencias complejas o alto requisito de portabilidad/RTO** y **dejar nativos los servicios ligados a discos de bloque, kernel o red base**:

| Servicio | Sede | Despliegue | Justificación técnica |
| :--- | :--- | :--- | :--- |
| **Keycloak + PostgreSQL** | Xalapa (A) | **Contenedor** | Aísla la JVM (limitada a `-Xms256m -Xmx512m`), permite importar el *Realm* `sierraverde` por código y garantiza recuperación en segundos ante destrucción del contenedor en el simulacro. |
| **Roundcube Webmail** | Coatepec (B) | **Contenedor** | Aplicación web PHP sin estado crítico; contenedorizarla evita instalar Apache/PHP y extensiones en la VM de correo/almacenamiento. |
| **Zabbix 7.0 (Server + Frontend + BD)** | Huatusco (C) | **Contenedor** | Pila multicapa (servidor, interfaz web Nginx/PHP y base de datos) mucho más limpia, rápida e idempotente de desplegar vía Compose que con paquetes nativos. |
| **Portal (FastAPI + PostgreSQL + Caddy)** | Azure (C) | **Contenedor** | Garantiza paridad entre pruebas locales y Azure, facilita el HTTPS automático con Caddy + Let's Encrypt y minimiza el RTO en la nube. |
| **Pruebas de carga (`k6`)** | Host Demo (A/C) | **Contenedor efímero** | Evita instalar dependencias locales y asegura métricas reproducibles en cualquier equipo del equipo. |
| **Bind9 (DNS)** | Xalapa (A) | **Nativo** | Infraestructura de red base de la que dependen las propias VMs y contenedores; dejarlo nativo evita conflictos en el puerto 53 y facilita validar idempotencia de zonas. |
| **OpenLDAP** | Xalapa (A) | **Nativo** | Infraestructura crítica desacoplada de Docker; ligero en `systemd`, aprovisionamiento idempotente desde `usuarios.yml` y ACLs seguras vía `ldapi:///`.|
| **Postfix + Dovecot + OpenDKIM** | Coatepec (B) | **Nativo** | Configuración ya dominada en Debian 13, fácil de templatizar con Ansible y directa para demostrar corrección de deriva en archivos de configuración. |
| **`mdadm` (RAID 1) + Samba + NFS** | Coatepec (B) | **Nativo** | Operan directamente sobre dispositivos de bloque virtuales (`/dev/sdb`, `/dev/sdc`), cuotas del sistema de archivos y permisos del SO; esencial para monitorear y reconstruir fallos de disco en el simulacro. |
| **WireGuard y Zabbix Agents** | Varias sedes | **Nativo** | Requieren administrar interfaces y tablas de ruteo del kernel (`wg0`) y leer métricas reales del sistema operativo y del arreglo RAID. |
| **Windows Server 2025 (GUI)** | Córdoba (C) | **VM Nativa** | Requisito obligatorio de la sede Córdoba como nodo Windows automatizado por WinRM. |

## 5. Consecuencias aceptadas

* **Ventajas obtenidas:**
  * Cumplimiento holgado de la Unidad 6 con 5 pilas contenedorizadas y configuración 100% declarativa.
  * Consumo de RAM controlado al compartir el kernel Linux de cada VM Debian 13 sin el *overhead* de un orquestador como `k3s`.
  * Paridad total del portal de trazabilidad entre pruebas locales y Azure.
  * Recuperación rápida (RTO mínimo) durante el simulacro de desastre al separar el código del contenedor de sus datos en volúmenes persistentes respaldados.
* **Compromisos y riesgos asumidos:**
  * Requiere instalar Docker Engine en tres VMs locales (`xal-id01`, `coa-srv01`, `hua-mon01`) y en `az-portal01`, lo que incrementa ligeramente el tiempo del primer aprovisionamiento al descargar imágenes base.
  * Es obligatorio fijar versiones explícitas de imágenes (*tags* fijos en lugar de `latest`) para garantizar reproducibilidad e idempotencia.
  * Los contenedores en Azure (`FastAPI`) deben configurarse explícitamente para resolver `sso.sierraverde.test` a través del túnel WireGuard (`10.10.10.10`).

## 6. Fuentes consultadas

* Docker Inc. *Docker Compose Overview & Resource Constraints*. https://docs.docker.com/compose/
* Ansible Community. *`community.docker.docker_compose_v2` Module Documentation*. https://docs.ansible.com/ansible/latest/collections/community/docker/docker_compose_v2_module.html
* Zabbix LLC. *Zabbix 7.0 Official Docker Installation*. https://www.zabbix.com/documentation/7.0/en/manual/installation/containers
* Keycloak Project. *Running Keycloak in a Container*. https://www.keycloak.org/server/containers
* Grafana Labs. *k6 Docker Execution*. https://grafana.com/docs/k6/latest/set-up/install-k6/#docker

**Firma del responsable:** Integrante B / C (con validación de Integrante A)