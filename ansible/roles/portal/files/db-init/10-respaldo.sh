#!/bin/sh
# Se ejecuta solo al inicializar la base por primera vez.
# Crea un rol de solo lectura para que coa-srv01 haga pg_dump por el túnel.
set -e
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<SQL
CREATE ROLE respaldo LOGIN PASSWORD '${BACKUP_PASSWORD}';
GRANT pg_read_all_data TO respaldo;
SQL
