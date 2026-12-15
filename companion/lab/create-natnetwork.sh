#!/usr/bin/env bash
# Creates (or verifies) the isolated lab network used by the whole book.
# Host: Linux/macOS shell. On Windows use create-natnetwork.ps1.
# Network: labnet 10.30.0.0/24, VirtualBox DHCP OFF, port forwards for SSH and web UIs.
#
# If the network already exists the script does NOT silently accept it: it compares the settings with the lab
# specification and either fixes the harmless difference (DHCP on -> off) or stops with a clear message.
# It never changes the address range of an existing network (another VM might use it).
set -euo pipefail

NAME=labnet
NET=10.30.0.0/24
GATEWAY=10.30.0.1
declare -A FORWARDS=(
  [ssh]="ssh:tcp:[127.0.0.1]:2222:[10.30.0.10]:22"
  [web]="web:tcp:[127.0.0.1]:8080:[10.30.0.10]:80"
  [zabbix]="zabbix:tcp:[127.0.0.1]:8081:[10.30.0.10]:8081"
)

# Output of `VBoxManage list natnetworks` has one block per network that starts with "NetworkName:".
show() { VBoxManage list natnetworks | awk -v n="$NAME" '
  /^NetworkName:/ { in_block = ($2 == n) }
  in_block { print }'; }

block="$(show || true)"
if [[ -z "$block" ]]; then
  VBoxManage natnetwork add --netname "$NAME" --network "$NET" --enable --dhcp off
  block="$(show)"
else
  echo "NAT network $NAME already exists. Checking it against the lab specification..."
  have_net="$(awk '/^Network:/ {print $2}' <<<"$block")"
  if [[ "$have_net" != "$NET" ]]; then
    echo "STOP: $NAME uses $have_net, the lab needs $NET. Remove it (VBoxManage natnetwork remove --netname $NAME) only if no VM uses it, then run this script again." >&2
    exit 1
  fi
  if grep -Eq '^DHCP Enabled:[[:space:]]+Yes' <<<"$block"; then
    echo "DHCP is ON; the lab needs it OFF (dnsmasq is the only DHCP server). Switching it off."
    VBoxManage natnetwork modify --netname "$NAME" --dhcp off
  fi
  if grep -Eq '^Enabled:[[:space:]]+No' <<<"$block"; then
    VBoxManage natnetwork modify --netname "$NAME" --enable
  fi
  block="$(show)"
fi

# Port forwards: add only the missing ones; any failure stops the script.
for key in ssh web zabbix; do
  rule="${FORWARDS[$key]}"
  if grep -qF "$rule" <<<"$block"; then
    echo "forward present: $rule"
  else
    echo "adding forward: $rule"
    VBoxManage natnetwork modify --netname "$NAME" --port-forward-4 "$rule"
  fi
done

block="$(show)"
echo "--- result ---"
echo "$block"
grep -Eq '^DHCP Enabled:[[:space:]]+No' <<<"$block" || { echo "ERROR: DHCP is not disabled." >&2; exit 1; }
gw="$(awk '/^IP:/ {print $2}' <<<"$block")"
if [[ -n "$gw" && "$gw" != "$GATEWAY" ]]; then
  echo "NOTE: VirtualBox reports the gateway as $gw, not $GATEWAY. Use $gw as the gateway in the book's steps (Day 2, Day 11)." >&2
fi
