#!/usr/bin/env bash
# Reproduce the systemd-resolved situation (something already listening on 127.0.0.53:53) and show
# (a) a default wildcard dnsmasq cannot start, (b) the book's bind-interfaces config can,
# (c) the after-AD config serves DHCP only and advertises dc01 (10.30.0.5) as DNS.
set -uo pipefail
export MSYS_NO_PATHCONV=1
NET=labtest-net6
docker rm -f labtest6 >/dev/null 2>&1; docker network rm $NET >/dev/null 2>&1
docker network create --subnet 10.30.0.0/24 --gateway 10.30.0.1 $NET >/dev/null || exit 1
docker run --rm --name labtest6 --network $NET --ip 10.30.0.10 --cap-add NET_ADMIN --cap-add NET_RAW \
  -v "E:/AI/Project/v2/companion/day05:/cfg:ro" ubuntu:24.04 bash -c '
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq dnsmasq python3 iproute2 >/dev/null 2>&1
  ip addr add 127.0.0.53/8 dev lo 2>/dev/null
  python3 - <<PY &
import socket,time
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.bind(("127.0.0.53",53)); time.sleep(120)
PY
  sleep 2
  echo "--- stand-in for systemd-resolved listening:"; ss -lun | grep -E ":53 " 
  echo "--- (a) wildcard dnsmasq (no bind-interfaces):"
  printf "port=53\nno-resolv\nserver=1.1.1.1\n" > /tmp/default.conf
  timeout 5 dnsmasq --no-daemon --conf-file=/tmp/default.conf 2>&1 | head -3
  echo "--- (b) book config (bind-interfaces + listen-address):"
  sed "s/enp0s3/eth0/" /cfg/dnsmasq-lab.conf > /tmp/lab.conf; mkdir -p /var/lib/misc
  timeout 5 dnsmasq --no-daemon --conf-file=/tmp/lab.conf 2>&1 | head -4
  echo "--- (c) after-AD config:"
  sed "s/enp0s3/eth0/" /cfg/dnsmasq-after-ad.conf > /tmp/ad.conf
  timeout 5 dnsmasq --no-daemon --conf-file=/tmp/ad.conf 2>&1 | head -4
  true'
docker network rm $NET >/dev/null 2>&1
