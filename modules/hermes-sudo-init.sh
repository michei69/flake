#!/bin/sh
# runs as root at every container start, before the gateway
if ! command -v sudo >/dev/null 2>&1; then
    apt-get update -qq
    apt-get install -y -qq sudo
fi

# passwordless sudo for the hermes user
echo 'hermes ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/hermes
chmod 440 /etc/sudoers.d/hermes
