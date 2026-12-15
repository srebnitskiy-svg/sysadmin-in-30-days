#!/usr/bin/env bash
# Runs inside ubuntu:24.04 with /work mounted read-only.  Isolated test, no host changes.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq shellcheck dnsmasq-base dnsmasq >/dev/null 2>&1 || apt-get install -y -qq shellcheck dnsmasq >/dev/null 2>&1
echo "== shellcheck $(shellcheck --version | sed -n 2p)"
rc=0
for f in $(find /work/companion -name '*.sh' | sort); do
  if shellcheck -x "$f"; then echo "OK   $f"; else echo "FAIL $f"; rc=1; fi
done
echo "== dnsmasq $(dnsmasq --version | head -1)"
echo "-- default /etc/dnsmasq.conf active lines:"
grep -v '^\s*#' /etc/dnsmasq.conf | grep -v '^\s*$'
for c in /work/companion/day05/dnsmasq-lab.conf /work/companion/day05/dnsmasq-after-ad.conf; do
  if dnsmasq --test -C "$c"; then echo "OK   dnsmasq --test $c"; else echo "FAIL dnsmasq --test $c"; rc=1; fi
done
exit $rc
