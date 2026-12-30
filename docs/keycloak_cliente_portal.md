# Cliente OIDC `portal` en Keycloak

Lo crea el rol `ansible/roles/keycloak_portal_client` (play "Clientes OIDC en Keycloak" de `site.yml`),
vía API con kcadm dentro del contenedor. Es idempotente y funciona aunque el realm ya exista.
El secreto sale de `vault_portal_oidc_secret`; las redirecciones están en `defaults/main.yml`
(sandboxes dev-a, dev-b, dev-c y demo).
