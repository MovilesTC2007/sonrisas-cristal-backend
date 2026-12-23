#!/bin/sh
# Keeps the list of proxies that may tell nginx the real client address.
# Looking the tunnel up here instead of naming it in nginx.conf means the start order
# doesn't matter: nginx won't start if a name in its config doesn't resolve, and it
# never looks the name up again.
set -eu

OUT=/run/trusted_proxies.conf

trusted_proxies() {
  # Nothing is trusted while the tunnel is down
  { timeout 3 getent hosts cloudflared || true; } | awk '{ print "set_real_ip_from " $1 ";" }'
  # Tailscale Funnel runs on the host, so its requests arrive from this network's gateway
  ip route | awk '$1 == "default" { print "set_real_ip_from " $3 ";" }'
}

trusted_proxies > "$OUT"

while sleep 5; do
  current=$(trusted_proxies)
  if [ "$current" != "$(cat "$OUT")" ]; then
    echo "$current" > "$OUT"
    echo "trusted proxies changed, reloading nginx" >&2
    nginx -s reload || true
  fi
done &
