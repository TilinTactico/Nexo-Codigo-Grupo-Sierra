.PHONY: help check-host require-env deps up-lab up-cloud up provision all verify k6 destroy-lab destroy-cloud destroy

# Sandbox de Azure: dev-a | dev-b | dev-c | demo. Obligatorio, sin valor por defecto,
# porque aplicar otro ENV sobre el mismo estado de OpenTofu reemplaza los recursos.
ENV ?=
# true = certificado de pruebas de Let's Encrypt; en la demo usar ACME_STAGING=false
ACME_STAGING ?= true
# Llave SSH para az-portal01 (debe coincidir con ansible/inventory/hosts.yml)
AZ_KEY ?= $(HOME)/.ssh/id_ed25519_azure
# IP pública desde la que Ansible entra por SSH a Azure
SSH_CIDR ?= $(shell curl -4 -sf https://api.ipify.org)/32

# Credenciales de Azure desde .env (ignorado por Git)
-include .env
export ARM_SUBSCRIPTION_ID ARM_TENANT_ID

AZ_FQDN = nexo-$(ENV).northcentralus.cloudapp.azure.com
ANSIBLE_VARS = -e az_fqdn=$(AZ_FQDN)
TF_VARS = -var="env=$(ENV)" -var="ssh_public_key_path=$(AZ_KEY).pub" -var="ssh_allowed_cidr=$(SSH_CIDR)"

help:
	@echo "Objetivos disponibles para NEXO como Codigo:"
	@echo "  make check-host            - Valida herramientas y /etc/vbox/networks.conf"
	@echo "  make up-lab                - Levanta VMs locales con Vagrant"
	@echo "  make up-cloud ENV=x        - Crea los recursos de Azure con OpenTofu"
	@echo "  make up ENV=x              - Levanta laboratorio local + nube"
	@echo "  make provision ENV=x       - Configura todo con Ansible"
	@echo "  make all ENV=x             - up + provision (desde un entorno vacio)"
	@echo "  make verify ENV=x          - Comprueba la conexion con todos los nodos"
	@echo "  make k6 ENV=x              - Prueba de carga contra el portal"
	@echo "  make destroy ENV=x         - Destruye laboratorio local y nube"

check-host:
	@grep -q "10.10.0.0/18" /etc/vbox/networks.conf || (echo "ERROR: Falta '* 10.10.0.0/18' en /etc/vbox/networks.conf"; exit 1)
	@VBoxManage --version
	@vagrant --version
	@tofu version | head -n 1
	@ansible --version | head -n 1
	@echo "Host listo."

require-env:
	@test -n "$(ENV)" || (echo "ERROR: indica el sandbox, por ejemplo ENV=dev-c"; exit 1)

deps:
	ansible-galaxy collection install community.general community.docker community.windows ansible.windows ansible.posix

up-lab:
	cd vagrant && vagrant up

up-cloud: require-env
	cd opentofu && tofu init && tofu apply $(TF_VARS) -auto-approve

up: require-env up-lab up-cloud

# El orden importa: el portal necesita el túnel, y el túnel necesita Huatusco
provision: require-env deps
	cd ansible && ansible az-portal01 -m wait_for_connection $(ANSIBLE_VARS)
	cd ansible && ansible-playbook site.yml $(ANSIBLE_VARS)
	cd ansible && ansible-playbook wireguard.yml $(ANSIBLE_VARS)
	cd ansible && ansible-playbook portal.yml $(ANSIBLE_VARS) -e portal_acme_staging=$(ACME_STAGING)

all: require-env up provision

verify: require-env
	cd ansible && ansible 'all:!cordoba' -m ping $(ANSIBLE_VARS)
	cd ansible && ansible cordoba -m ansible.windows.win_ping

k6: require-env
	cd ansible && ansible-playbook k6.yml $(ANSIBLE_VARS) -e k6_staging=$(ACME_STAGING)

destroy-lab:
	cd vagrant && vagrant destroy -f

destroy-cloud: require-env
	cd opentofu && tofu destroy $(TF_VARS) -auto-approve

destroy: require-env destroy-cloud destroy-lab
