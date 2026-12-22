# ADR-04: Capa de Nube Pública (Azure for Students)

* **ID:** ADR-04
* **Proyecto:** NEXO como Código — Grupo Sierra Verde Agroindustrial S.A. de C.V.
* **Estado:** Aprobado
* **Fecha:** 20 de diciembre de 2026
* **Responsable:** Khristian Pommier Gomez

## 1. Contexto

De acuerdo con la Línea Base del proyecto **NEXO como Código**, la capa de nube pública en Azure aloja el punto de acceso público del portal de trazabilidad y los respaldos externos asociados a la Sede Coatepec (Integrante B):

* Red virtual **VNet** `10.10.100.0/24`.
* **NSG** con reglas para **UDP 51820** (WireGuard) y **TCP 80/443** (HTTP/HTTPS).
* Máquina virtual **`az-portal01`** ejecutando FastAPI (Authlib OIDC), PostgreSQL y Caddy (TLS con Let's Encrypt) sobre `<nombre>.<región>.cloudapp.azure.com`.
* Túnel **WireGuard** con interfaz `10.10.200.1`.
* **Azure Blob Storage** para respaldos provenientes de Coatepec (`coa-srv01`).
* Aprovisionamiento mediante **OpenTofu** (`azurerm`) con *sandboxes* aislados por `var.env`.

Las comprobaciones previas en la suscripción educativa activa (*Azure for Students*, cuyos identificadores `ARM_SUBSCRIPTION_ID` y `ARM_TENANT_ID` se gestionan únicamente mediante variables de entorno locales fuera de Git) evidenciaron:

* La política **Allowed resource deployment regions** restringe el despliegue a: `belgiumcentral`, `brazilsouth`, `swedencentral`, `canadacentral` y `northcentralus`.
* En `northcentralus`, los tamaños `Standard_B1ms`, `Standard_B2s`, `Standard_B2ls_v2` y `Standard_B2s_v2` reportan `NotAvailableForSubscription`; en cambio, **`Standard_B2als_v2`** (2 vCPU AMD, 4 GB RAM, Gen2) sí está disponible y se validó con una prueba real de creación y eliminación de VM.

## 2. Opciones consideradas

* **Azure for Students (seleccionada):** suscripción educativa con crédito inicial de 100 USD sin tarjeta de crédito, integración directa con `azurerm` en OpenTofu y regiones habilitadas por política en Norteamérica (`northcentralus`, `canadacentral`).
* **AWS Academy / AWS Free Tier:** alternativa viable con S3 y ecosistema maduro, pero sujeta a límites de duración de laboratorios académicos o restricciones de capa gratuita que complican la operación sostenida.
* **Google Cloud Platform (GCP):** buena compatibilidad IaC y cercanía regional, pero requiere validar elegibilidad educativa y cambiar el proveedor respecto a la línea base `azurerm`.
* **Oracle Cloud Free Tier:** atractiva por su capa gratuita teórica, pero propensa a falta de capacidad (*stock-outs*) en regiones solicitadas y mayor fricción operativa.

## 3. Criterios de comparación

| Criterio | Azure for Students | AWS Academy / Free Tier | GCP | Oracle Cloud Free Tier |
| :--- | :--- | :--- | :--- | :--- |
| **Acceso sin tarjeta de crédito** | Sí (validación académica) | Variable según programa | Sujeto a promoción/cuenta | Sujeto a verificación |
| **Crédito / saldo disponible** | 100 USD (84.84 USD remanentes) | Limitado por lab / cuotas | Variable | Capa gratuita acotada |
| **Compatibilidad OpenTofu** | Alta (`azurerm`, alineado a línea base) | Alta (`aws`) | Alta (`google`) | Media-alta (`oci`) |
| **Almacenamiento de objetos** | Azure Blob Storage | Amazon S3 | Cloud Storage | Object Storage |
| **Regiones cercanas** | `northcentralus` (68 ms), `canadacentral` (86 ms) | Según cuenta/lab | Según cuenta | Sujeta a capacidad |
| **Destrucción total (`tofu destroy`)** | Directa por *sandbox* (`var.env`) | Directa por *stack* | Directa por proyecto | Directa, con resguardos |

## 4. Decisión

Se selecciona **Azure for Students** con los parámetros congelados **`location = "northcentralus"`** y **`vm_size = "Standard_B2als_v2"`** (imagen Linux **Generación 2**).

### ¿Costo estimado mensual?

* **Ejecución continua (24/7, ~730 h/mes — tarifas de referencia en `northcentralus`):**
  * VM `Standard_B2als_v2` (Linux): `0.0376 USD/h` ≈ **27.45 USD/mes**.
  * IP pública estática Standard: `0.005 USD/h` ≈ **3.65 USD/mes**.
  * Disco OS Standard SSD E4 (LRS): **2.40 USD/mes** (sin operaciones).
  * Blob Storage Hot LRS: `0.0208 USD/GB-mes` (**~0.10–0.21 USD/mes** para 5–10 GB).
  * **Subtotal 24/7 (sin egress):** **~33.60–33.71 USD/mes**.
* **Proyección real con `tofu destroy` fuera de pruebas y defensa:**
  * Se proyectan ~46 horas activas totales (3 integrantes × 4 sesiones × 3 h = 36 h de pruebas + ~10 h de ensayos y defensa). A tarifa horaria de cómputo e IP pública (`0.0426 USD/h`), el gasto estimado es de **~1.96 USD**, más cargos mínimos de disco OS y Blob Storage mientras el *sandbox* esté levantado. Con un saldo remanente verificado de **84.84 USD** (de los 100 USD iniciales, tras 15.16 USD de consumo previo), el proyecto cuenta con amplio margen de crédito.

### ¿Región y latencia?

* **Región elegida:** `northcentralus` (Illinois, Estados Unidos).
* **Disponibilidad:** confirmada en la política de regiones permitidas de la suscripción y validada con creación real de `Standard_B2als_v2`.
* **Latencia medida:** **68 ms** (frente a **86 ms** en `canadacentral` y **179 ms** en `brazilsouth`).

### ¿Riesgo de dependencia del proveedor (*vendor lock-in*)?

El acoplamiento se acota estrictamente a la capa de infraestructura y almacenamiento de objetos (**OpenTofu `azurerm`** y **Azure Blob Storage**). La carga útil permanece portable mediante:

* FastAPI, PostgreSQL y Caddy empaquetados en **Docker Compose**.
* **WireGuard** agnóstico al proveedor de nube.
* Respaldos lógicos estándar generados con **`pg_dump`**.

## 5. Consecuencias aceptadas

* **Ventajas:** alineación total con la línea base `azurerm`, latencia competitiva (68 ms), mayor holgura de memoria en la VM (4 GB RAM en `Standard_B2als_v2`) y limpieza reproducible mediante `tofu destroy`.
* **Riesgos y compromisos:** restricciones regionales de cuentas educativas, indisponibilidad de SKUs clásicos (`Standard_B1ms` / `Standard_B2s`) que exige usar imágenes **Gen2** en OpenTofu para `Standard_B2als_v2`, y disciplina obligatoria de ejecutar `tofu destroy` al término de cada sesión para preservar el saldo remanente de 84.84 USD hasta la defensa.

## 6. Fuentes consultadas

* Azure Pricing Calculator: https://azure.microsoft.com/pricing/calculator/
* Azure for Students (términos y oferta): https://azure.microsoft.com/free/students/
* Regiones de Azure (documentación oficial): https://learn.microsoft.com/azure/reliability/regions-list
* Proveedor `azurerm` para OpenTofu / Terraform Registry: https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs

**Firma del responsable:** Integrante C — Sedes Córdoba / Huatusco / Nube Azure