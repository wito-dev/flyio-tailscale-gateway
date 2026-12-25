#!/bin/bash

# fail fast
set -e

# give tailscaled time to initialize
echo "starting tailscaled"
tailscaled &

echo "waiting for tailscaled full startup"
sleep 5

## Forwarding the traffic directly from the kernel would be nice, but 
## Fly.io's firecracker VM's probably don't have the required kernel modules?
## I don't know, what is the exact problem, but it doesn't work. :(
#
#
# echo "configuring forwarding"
# sysctl -w net.ipv4.ip_forward=1

# echo "updating firewall rules"
# nft add table ip nat
# nft -- add chain ip nat prerouting \{ type nat hook prerouting priority -100 \; \}
# nft -- add chain ip nat postrouting \{ type nat hook postrouting priority 100 \; \}
# nft add rule ip nat prerouting tcp dport 80 dnat to $TARGET_IP
# nft add rule ip nat prerouting tcp dport 443 dnat to $TARGET_IP
# nft add rule ip nat postrouting ip daddr $TARGET_IP masquerade


echo "setting up tailscale VPN"
tailscale up --hostname gateway --auth-key $TAILSCALE_AUTH_KEY

echo "starting forwarders"
# -T: drop connections idle this long. Crawlers open several per second, and
# 10 minutes of idle ones filled the 3000 connection limit in fly.toml.
socat -d -d -T 180 TCP4-LISTEN:80,reuseaddr,fork,su=nobody TCP4:$TARGET_IP:80 &
socat -d -d -T 180 TCP4-LISTEN:443,reuseaddr,fork,su=nobody TCP4:$TARGET_IP:443 &
socat -d -d -T 180 UDP4-LISTEN:443,reuseaddr,fork,su=nobody UDP4:$TARGET_IP:443 &


# Watchdog: exit when the tunnel breaks, so Fly's restart policy brings up
# a fresh machine that logs in to Tailscale again. Fly service checks only
# take a machine out of load balancing and never restart it.
#   - tailscale not Running (logged out, node removed or expired): give up
#     after 3 failed checks (~1.5 min)
#   - target not reachable on :443: give up after 10 failed checks (~5 min),
#     so a short outage on the target does not cause a restart loop
watchdog() {
  local ts_fail=0 target_fail=0
  while sleep 30; do
    if tailscale status --json 2>/dev/null | grep -q '"BackendState": *"Running"'; then
      ts_fail=0
    else
      ts_fail=$((ts_fail + 1))
      echo "watchdog: tailscale not running ($ts_fail/3)"
    fi

    if timeout 5 bash -c "exec 3<>/dev/tcp/$TARGET_IP/443" 2>/dev/null; then
      target_fail=0
    else
      target_fail=$((target_fail + 1))
      echo "watchdog: $TARGET_IP:443 unreachable ($target_fail/10)"
    fi

    if [ "$ts_fail" -ge 3 ] || [ "$target_fail" -ge 10 ]; then
      echo "watchdog: tunnel is down, exiting so the machine restarts"
      return 1
    fi
  done
}
watchdog &

echo "waiting for the first process to exit"
# tailscaled, a forwarder or the watchdog exiting means the gateway is broken
wait -n || true
echo "a process exited, stopping"
exit 1
