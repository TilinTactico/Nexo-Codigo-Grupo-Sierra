.PHONY: help check-host up-lab up-cloud up provision verify destroy-lab destroy-cloud destroy

ENV ?= dev-a

help:
	@echo "Objetivos disponibles para NEXO como Codigo:"
	@echo "  make check-host     - Valida herramientas y /etc/vbox/networks.conf"
	@echo "  make up-lab         - Levanta VMs locales con Vagrant"
	@echo "  make up-cloud       - Aprovisiona Azure con OpenTofu (ENV=$(ENV))"
	@echo "  make up             - Levanta laboratorio local + nube Azure"
	@echo "  make provision      - Ejecuta el playbook maestro de Ansible"
	@echo "  make destroy-lab    - Destruye VMs locales de Vagrant"
	@echo "  make destroy-cloud  - Destruye recursos en Azure (ENV=$(ENV))"
	@echo "  make destroy        - Destruye laboratorio local y nube Azure"

check-host:
	@grep -q "10.10.0.0/18" /etc/vbox/networks.conf || (echo "ERROR: Falta '* 10.10.0.0/18' en /etc/vbox/networks.conf"; exit 1)
	@VBoxManage --version
	@vagrant --version
	@tofu version | head -n 1
	@ansible --version | head -n 1
	@echo "Host listo."

up-lab:
	cd vagrant && vagrant up

up-cloud:
	cd opentofu && tofu init && tofu apply -var="env=$(ENV)" -auto-approve

up: up-lab up-cloud

provision:
	cd ansible && ansible-playbook playbooks/site.yml

destroy-lab:
	cd vagrant && vagrant destroy -f

destroy-cloud:
	cd opentofu && tofu destroy -var="env=$(ENV)" -auto-approve

destroy: destroy-cloud destroy-lab
