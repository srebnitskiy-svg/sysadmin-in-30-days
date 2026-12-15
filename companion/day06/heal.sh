#!/usr/bin/env bash
# Day 6: undo every fault created by fault.sh.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo." >&2
  exit 1
fi

iface="$(ip -o -4 route show to 10.30.0.0/24 | awk '{print $3; exit}')"
resolvectl revert "$iface" 2>/dev/null || true   # drops the temporary DNS override set by fault.sh dns
netplan apply                                    # restores the default route from /etc/netplan/*.yaml
systemctl start nginx 2>/dev/null || true
echo "Healed. Verify with:  ip route ; resolvectl status | head -20 ; systemctl is-active nginx"
