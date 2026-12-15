#!/usr/bin/env bash
# Rebuild path for srv-linux (used after Day 16's "lose the machine" drill, and any time the VM is gone).
#
# What you do by hand first (about 15 minutes):
#   1. Create a new VM named srv-linux (2 vCPU, 3 GB RAM, 25 GB disk) attached to NAT Network labnet.
#   2. Install Ubuntu Server 24.04 LTS with the SSH server option, create your admin user.
#   3. Attach the EXISTING backup disk (backup.vdi) as the second disk. Do not format it.
#   4. Configure the static address (companion/day02/netplan-lab.yaml), reboot, log in over SSH.
# Then run this script:  sudo ./bootstrap-srv-linux.sh
#
# It installs the lab packages and puts the lab configuration files in place. It does NOT restore data:
# do that with restic (Day 16).
set -euo pipefail

if [[ $EUID -ne 0 ]]; then echo "Run with sudo." >&2; exit 1; fi
if ! grep -q 'VERSION_ID="24.04"' /etc/os-release; then
  echo "Written for Ubuntu 24.04 LTS. Check the package names before using another release." >&2
  exit 1
fi
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
apt-get install -y -qq nginx dnsmasq restic ansible rsync at curl dnsutils

# Web site (Day 9)
install -d -m 0755 /var/www/lab
install -m 0644 "$HERE/day09/index.html" /var/www/lab/index.html
install -m 0644 "$HERE/day09/lab-site.conf" /etc/nginx/sites-available/lab
ln -sf /etc/nginx/sites-available/lab /etc/nginx/sites-enabled/lab
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable --now nginx
systemctl reload nginx

# DHCP/DNS (Day 5). Use the AFTER-AD file once dc01 is the domain's DNS server (Day 12 onward).
if [[ "${AFTER_AD:-0}" == "1" ]]; then
  install -m 0644 "$HERE/day05/dnsmasq-after-ad.conf" /etc/dnsmasq.d/lab.conf
else
  install -m 0644 "$HERE/day05/dnsmasq-lab.conf" /etc/dnsmasq.d/lab.conf
fi
dnsmasq --test
systemctl enable dnsmasq
systemctl restart dnsmasq

# Sample data (Day 3) - only if the directory is empty, so a restore is never mixed with fresh samples.
if [[ -z "$(ls -A /srv/data 2>/dev/null || true)" ]]; then
  echo "/srv/data is empty. Either restore it from restic (Day 16) or create samples:  $HERE/day03/make-sample-data.sh"
fi

# SSH hardening drop-in is NOT installed automatically: prove key login first (Day 10).
echo "Bootstrap finished. Next: mount the backup disk, restore /srv/data with restic, run the checks in the book."
