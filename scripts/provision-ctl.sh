#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update -y
apt-get install -y \
  ansible \
  git \
  make \
  curl \
  dnsutils \
  ldap-utils \
  jq \
  sshpass \
  python3-winrm

# Colecciones bajo el usuario vagrant (no root)
su - vagrant -c "ansible-galaxy collection install community.general ansible.windows"

# Garantizar que Ansible siempre lea el ansible.cfg del repo
grep -q 'ANSIBLE_CONFIG=' /home/vagrant/.bashrc || \
  echo 'export ANSIBLE_CONFIG=/home/vagrant/nexo-como-codigo/ansible/ansible.cfg' >> /home/vagrant/.bashrc

echo "[OK] ctl-ans01 listo. Recuerda colocar tu archivo ansible/.vault_pass antes de correr playbooks."