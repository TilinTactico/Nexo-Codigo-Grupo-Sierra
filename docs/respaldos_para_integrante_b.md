# Respaldos de la BD del portal: lo que necesita el Integrante B

## 1. Base de datos (por el túnel WireGuard)

| Dato | Valor |
| :--- | :--- |
| Host | `10.10.100.10` (alcanzable desde la LAN por la ruta `10.10.100.0/24 via 10.10.40.10`) |
| Puerto / base | `5432` / `portal` |
| Usuario (solo lectura) | `respaldo` |
| Contraseña | variable del Vault `vault_portal_backup_password` |

```bash
PGPASSWORD="{{ vault_portal_backup_password }}" pg_dump -h 10.10.100.10 -U respaldo -d portal | gzip > /ruta/raid/portal-$(date +%F-%H%M).sql.gz
```

## 2. Blob Storage (copia externa)

Las credenciales NO se pasan por chat ni por Git. Quien levanta Azure con `tofu apply`
ejecuta `./scripts/exportar-blob.sh`, que crea `ansible/group_vars/all/azure_blob.yml`
(ignorado por Git, cifrado con Vault si es posible) con tres variables:

| Variable | Contenido |
| :--- | :--- |
| `azure_blob_account` | nombre de la cuenta de Storage (cambia en cada sandbox) |
| `azure_blob_container` | `respaldos` |
| `azure_blob_sas` | token SAS (solo Blob; leer, escribir, listar, crear; sin borrar; 30 días) |

Subida de un archivo desde `coa-srv01` (sin instalar nada extra):

```bash
ARCHIVO=/ruta/raid/portal-2026-12-30-0300.sql.gz
curl -sS -f -X PUT -H "x-ms-blob-type: BlockBlob" --data-binary @"$ARCHIVO" \
  "https://{{ azure_blob_account }}.blob.core.windows.net/{{ azure_blob_container }}/$(basename "$ARCHIVO")?{{ azure_blob_sas }}"
```

El token no permite borrar: la rotación de respaldos viejos se hace en el RAID local.
En un sandbox propio de B (`dev-b`) el script se ejecuta con su propio `tofu apply`.
