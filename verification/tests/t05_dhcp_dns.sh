#!/usr/bin/env bash
# Host-side orchestration (docker CLI). Runs dnsmasq with the book's lab config on a throwaway
# Docker bridge 10.30.0.0/24 and requests a lease from a second container.
set -uo pipefail
export MSYS_NO_PATHCONV=1
NET=labtest-net
docker rm -f labtest-dnsmasq labtest-client >/dev/null 2>&1
docker network rm $NET >/dev/null 2>&1
docker network create --subnet 10.30.0.0/24 --gateway 10.30.0.1 $NET >/dev/null || exit 1
docker run -d --name labtest-dnsmasq --network $NET --ip 10.30.0.10 --cap-add NET_ADMIN --cap-add NET_RAW \
  -v "E:/AI/Project/v2/companion/day05:/cfg:ro" ubuntu:24.04 bash -c '
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq dnsmasq dnsutils >/dev/null 2>&1
  sed "s/enp0s3/eth0/" /cfg/dnsmasq-lab.conf > /etc/dnsmasq.d/lab.conf
  mkdir -p /var/lib/misc
  exec dnsmasq --no-daemon --conf-file=/dev/null --conf-dir=/etc/dnsmasq.d --log-facility=-' >/dev/null
sleep 30
echo "== dnsmasq log (first lines)"; docker logs labtest-dnsmasq 2>&1 | head -12
echo "== client requests a lease"
docker run --rm --name labtest-client --network $NET --cap-add NET_ADMIN --cap-add NET_RAW ubuntu:24.04 bash -c '
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq isc-dhcp-client iproute2 dnsutils >/dev/null 2>&1
  ip addr flush dev eth0
  dhclient -v -1 eth0 2>&1 | tail -6
  echo "--- address after DHCP:"; ip -4 -br addr show eth0
  echo "--- lease file:"; grep -E "fixed-address|option routers|option domain-name-servers|option domain-name |dhcp-lease-time" /var/lib/dhcp/dhclient.leases
  echo "--- DNS: local record via dnsmasq"; dig +short @10.30.0.10 srv-linux.corp.lab.test
  echo "--- DNS: forwarded name via dnsmasq"; dig +short +time=5 @10.30.0.10 example.com | head -2
'
echo "== dnsmasq log (DHCP exchange)"; docker logs labtest-dnsmasq 2>&1 | grep -E "DHCP" | head -12
docker rm -f labtest-dnsmasq >/dev/null 2>&1; docker network rm $NET >/dev/null 2>&1
