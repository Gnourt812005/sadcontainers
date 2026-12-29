#!/usr/bin/env bash
# SPOILER: create a mismatched handler notification and an obsolete destination override.
set -euo pipefail

mkdir -p /srv/harbor-deploy/{host_vars,roles/site/{defaults,tasks,handlers,templates}} /srv/harbor/{public,archive}
cat > /srv/harbor-deploy/ansible.cfg <<'S'
[defaults]
inventory = inventory.ini
retry_files_enabled = False
interpreter_python = /usr/bin/python3
S
cat > /srv/harbor-deploy/inventory.ini <<'S'
[web]
harbor ansible_connection=local
S
cat > /srv/harbor-deploy/release.yml <<'S'
release: harbor-2026.12
S
cat > /srv/harbor-deploy/host_vars/harbor.yml <<'S'
site_root: /srv/harbor/archive
S
cat > /srv/harbor-deploy/site.yml <<'S'
- name: Publish harbor site
  hosts: web
  gather_facts: false
  become: true
  vars_files:
    - release.yml
  roles:
    - site
S
cat > /srv/harbor-deploy/roles/site/defaults/main.yml <<'S'
site_root: /srv/harbor/public
S
cat > /srv/harbor-deploy/roles/site/tasks/main.yml <<'S'
- name: Publish landing page
  ansible.builtin.template:
    src: index.html.j2
    dest: "{{ site_root }}/index.html"
    owner: root
    group: root
    mode: '0644'
  notify: Reload web server
S
cat > /srv/harbor-deploy/roles/site/handlers/main.yml <<'S'
- name: Reload nginx
  ansible.builtin.service:
    name: nginx
    state: reloaded
S
cat > /srv/harbor-deploy/roles/site/templates/index.html.j2 <<'S'
Harbor release: {{ release }}
S
cat > /srv/harbor/public/index.html <<'S'
Harbor maintenance: previous release
S
cat > /etc/nginx/sites-available/harbor <<'S'
server {
    listen 8643;
    server_name _;
    root /srv/harbor/public;
    location / { try_files $uri $uri/ =404; }
}
S
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/harbor /etc/nginx/sites-enabled/harbor
nginx -t
systemctl enable --now nginx
