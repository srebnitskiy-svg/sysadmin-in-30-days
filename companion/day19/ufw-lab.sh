#!/usr/bin/env bash
# Day 19: a default-deny firewall for srv-linux with a built-in escape hatch.
#
# The classic mistake is enabling a firewall over SSH without allowing SSH. This script:
#   1. adds the allow rules FIRST
#   2. checks that the `at` daemon is really running, then schedules "ufw disable" in 5 minutes
#      as a safety net, and checks that the job exists
#   3. enables ufw
#   4. tells you how to cancel the safety net once you have tested a NEW SSH session
#
# The job belongs to ROOT (the script runs with sudo), so you list and cancel it with sudo:
#   sudo atq        and        sudo atrm JOB_NUMBER
#
# Ports for the lab (after Day 12 dnsmasq no longer answers DNS, so port 53 is NOT opened):
#   22/tcp SSH, 80/tcp web, 8081/tcp Zabbix web UI (Day 25), 67/udp DHCP server.
#   The Zabbix agent and server run on this same machine and talk over loopback, which ufw does not block.
#
# Usage:  sudo ./ufw-lab.sh            (applies)
#         DRY_RUN=1 ./ufw-lab.sh       (prints the commands only; does not need sudo)
set -euo pipefail

DRY_RUN="${DRY_RUN:-0}"
if [[ $EUID -ne 0 && "$DRY_RUN" != "1" ]]; then
  echo "Run with sudo (or use DRY_RUN=1 to preview)." >&2
  exit 1
fi

run() {
  if [[ "$DRY_RUN" == "1" ]]; then echo "[dry-run] $*"; else echo "+ $*"; "$@"; fi
}

if [[ "$DRY_RUN" != "1" ]]; then
  # No working safety net, no firewall: stop before changing anything.
  command -v at >/dev/null || { echo "'at' is not installed. Run: sudo apt install at" >&2; exit 1; }
  systemctl is-active --quiet atd || { echo "The 'atd' service is not running. Run: sudo systemctl enable --now atd" >&2; exit 1; }
fi

run ufw default deny incoming
run ufw default allow outgoing
run ufw allow 22/tcp comment 'ssh'
run ufw allow 80/tcp comment 'web'
run ufw allow 8081/tcp comment 'zabbix web'
run ufw allow 67/udp comment 'dhcp'

if [[ "$DRY_RUN" == "1" ]]; then
  echo "[dry-run] would schedule: echo '/usr/sbin/ufw disable' | at now + 5 minutes   (after checking atd)"
else
  before="$(atq | wc -l)"
  echo "/usr/sbin/ufw disable" | at now + 5 minutes 2>/dev/null
  after="$(atq | wc -l)"
  if (( after <= before )); then
    echo "The safety-net job was not created. Not enabling the firewall." >&2
    exit 1
  fi
  echo "Safety net scheduled: ufw will be switched OFF in 5 minutes unless you cancel it."
  echo "List it:    sudo atq"
  echo "Cancel it (only after a NEW ssh session works):   sudo atrm JOB_NUMBER   then   sudo atq   to confirm it is gone"
fi

run ufw --force enable
run ufw status verbose
