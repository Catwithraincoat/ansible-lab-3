#!/bin/sh
set -eu

if [ ! -f /root/.ssh/id_ed25519 ]; then
    ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519
fi
install -m 0644 /root/.ssh/id_ed25519.pub /keys/authorized_keys

# Оставляем мастер доступным для запуска playbook через docker compose exec.
exec sleep infinity
