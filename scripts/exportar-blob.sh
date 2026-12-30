#!/usr/bin/env bash
# Exporta las credenciales de Blob (salida de OpenTofu) a una variable de Ansible
# NO versionada: ansible/group_vars/all/azure_blob.yml (ignorada por Git).
# Uso (con Azure arriba, desde la raíz del repo):  ./scripts/exportar-blob.sh
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$RAIZ/ansible/group_vars/all/azure_blob.yml"

cd "$RAIZ/opentofu"
CUENTA="$(tofu output -raw blob_account)"
CONTENEDOR="$(tofu output -raw blob_container)"
SAS="$(tofu output -raw blob_sas)"
SAS="${SAS#\?}"            # sin el '?' inicial

umask 077
printf -- '---\nazure_blob_account: "%s"\nazure_blob_container: "%s"\nazure_blob_sas: "%s"\n' \
  "$CUENTA" "$CONTENEDOR" "$SAS" > "$DEST"

if command -v ansible-vault >/dev/null 2>&1 && [ -f "$RAIZ/.vault_pass" ]; then
  ansible-vault encrypt --vault-password-file "$RAIZ/.vault_pass" "$DEST" >/dev/null
  echo "OK: $DEST (cifrado con Vault)"
else
  echo "OK: $DEST (TEXTO PLANO, ignorado por Git)."
  echo "    Opcional, desde ctl-ans01:  ansible-vault encrypt group_vars/all/azure_blob.yml"
fi
git -C "$RAIZ" check-ignore -q "$DEST" || echo "ATENCION: agrega ansible/group_vars/all/azure_blob.yml a .gitignore"
