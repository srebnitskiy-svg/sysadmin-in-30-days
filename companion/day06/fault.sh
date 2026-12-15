#!/usr/bin/env bash
# Day 6: inject ONE reversible fault into srv-linux so you can practise the ladder.
# Nothing here is permanent: `sudo ./heal.sh` (or a reboot) undoes every fault.
#
# Usage:  sudo ./fault.sh gateway | dns | service
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo." >&2
  exit 1
fi

kind="${1:-}"
case "$kind" in
  gateway)
    # A default route that points to an address nobody owns: LAN works, outside does not.
    ip route replace default via 10.30.0.99 dev "$(ip -o -4 route show to 10.30.0.0/24 | awk '{print $3; exit}')"
    echo "Fault injected: wrong default gateway (10.30.0.99)."
    ;;
  dns)
    # Point the resolver to an unreachable documentation address (TEST-NET-1).
    iface="$(ip -o -4 route show to 10.30.0.0/24 | awk '{print $3; exit}')"
    resolvectl dns "$iface" 192.0.2.53
    echo "Fault injected: unreachable DNS server (192.0.2.53)."
    ;;
  service)
    systemctl stop nginx
    echo "Fault injected: nginx stopped (port 80 closed)."
    ;;
  *)
    echo "Usage: sudo $0 gateway|dns|service" >&2
    exit 2
    ;;
esac
echo "Now find it using only the ladder. Do not read this script again until you have a theory."
