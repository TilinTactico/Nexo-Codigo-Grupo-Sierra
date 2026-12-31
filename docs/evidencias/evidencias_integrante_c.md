# Evidencias — Integrante C: monitoreo, SSO, alertas y carga

**Proyecto:** NEXO como Código — Grupo Sierra Verde Agroindustrial
**Entorno:** `ENV=dev-c`
**Elaboró:** Khristian
**Fechas:** nodos, SSO y alertas del 30 de diciembre; prueba de carga del 31 de diciembre de 2026

## 1. Nodos monitoreados en Zabbix

Los cinco nodos (`az-portal01`, `coa-srv01`, `cor-win01`, `hua-mon01` y `xal-id01`) aparecen habilitados y con el agente disponible (`ZBX` en verde). `az-portal01` se monitorea por el túnel WireGuard (`10.10.200.1`) y tiene un escenario web. La captura también muestra problemas abiertos en `coa-srv01`, `cor-win01` y `xal-id01`.

![Hosts en Zabbix](capturas/01-hosts.png)

## 2. Prueba de carga con k6 (31 de diciembre, hacia las 14:01–14:03)

Carga de hasta 40 usuarios virtuales contra `/healthz` y `/publico/lotes/DEMO-001`, con el certificado real. Umbrales: menos de 1 % de errores y p95 menor de 800 ms. **Ambos se cumplieron:** 3938 peticiones, 0 % de errores y p95 de 76.6 ms.

Resumen `k6/resultados/k6-20261231-200310.txt` (la hora del nombre está en UTC):

```text
     ✓ healthz 200
     ✓ lote 200
     ✓ trae eventos

     checks.........................: 100.00% 5907 out of 5907
     data_received..................: 1.3 MB  10 kB/s
     data_sent......................: 171 kB  1.4 kB/s
   ✓ http_req_duration..............: avg=71.35ms  min=61.06ms med=67.05ms max=228.16ms p(90)=72.3ms   p(95)=76.6ms
   ✓ http_req_failed................: 0.00%   0 out of 3938
     http_reqs......................: 3938    32.581969/s
     iterations.....................: 1969    16.290984/s
     vus_max........................: 40      min=40           max=40
```

### Latencia del portal (escenario web de Zabbix)

Los dos pasos responden 200. Durante la prueba la latencia se mantuvo estable: cerca de 0.3 s en `healthz` y 0.07 s en `lote`. El máximo de la ventana (0.9 s en `healthz`) ocurre hacia las 14:13, después de la prueba.

![Latencia web](capturas/02-latencia-web.png)

### CPU y memoria de `az-portal01`

El pico de cambios de contexto (3.58 mil por segundo, 14:03) coincide con la prueba. La CPU subió solo a un nivel bajo en ese momento. El máximo de la hora (20 %, 13:37) es anterior a la prueba. La memoria se mantuvo cerca del 19 %. Zabbix toma muestras espaciadas, por lo que los picos breves pueden quedar suavizados.

![CPU jumps](capturas/03-cpu-saltos.png)

![CPU y memoria](capturas/04-cpu-memoria.png)

![Memoria, procesos y swap](capturas/05-memoria-procesos.png)

## 3. Inicio de sesión único (SSO) en Zabbix

Zabbix ofrece el acceso por SAML contra Keycloak.

![Botón de SSO](capturas/06-sso-boton.png)

Perfil del usuario `preyes` con la sesión iniciada en Zabbix.

![Perfil de preyes](capturas/07-sso-perfil.png)

## 4. Alertas por correo

Bandeja de `preyes@sierraverde.test` con avisos de `zabbix@sierraverde.test`, tanto de **Problema** como de **Resuelto**. El mensaje abierto corresponde a la caída del agente de `coa-srv01` (severidad *Average*); su resolución aparece dos minutos después.

La hora de *Inicio* dentro del mensaje (05:14 del día 30) está en UTC; el buzón muestra la hora local (23:14 del día 29).

![Correos de alerta](capturas/08-correo.png)

## 5. Otras métricas de `az-portal01`

Red pública (`eth0`) y túnel WireGuard (`wg0`), sin paquetes con error ni descartados. Los dos picos de recepción en `eth0` (13:37 y 13:46) son anteriores a la prueba. El disco usa el 8.6 % de su espacio.

![Red pública](capturas/09-red-publica.png)

![Túnel WireGuard](capturas/10-red-tunel.png)

![Espacio en disco](capturas/11-disco-espacio.png)

![Carga y disco](capturas/12-carga-disco.png)

![Uso de disco](capturas/13-disco-uso.png)

## 6. Envío de alertas (Action log)

La acción `NEXO alertas por correo` envió el aviso a `preyes@sierraverde.test` con estado **Sent** (31 de diciembre, 14:12). La hora de *Inicio* del mensaje (20:12) está en UTC.

![Action log](capturas/14-action-log.png)
