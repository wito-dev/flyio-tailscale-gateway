#!/usr/bin/env bash
set -eu
mkdir -p /data/netbird /data/caddy
export XDG_DATA_HOME=/data/caddy XDG_CONFIG_HOME=/data/caddy

/go/bin/netbird-server --config /etc/netbird/config.yaml &
caddy run --config /etc/caddy/Caddyfile --adapter caddyfile &

# Let SQLite close cleanly when Fly stops the machine.
trap 'kill $(jobs -p) 2>/dev/null; wait; exit 0' TERM INT

# Either one exiting stops the machine, and Fly restarts it.
wait -n || true
echo "a process exited, stopping" >&2
exit 1
