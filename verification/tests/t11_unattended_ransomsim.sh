#!/usr/bin/env bash
# unattended-upgrades dry run on Ubuntu 24.04, ufw-lab dry run, ransom-sim behaviour. Isolated container.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq unattended-upgrades shellcheck ufw >/dev/null 2>&1
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
for f in /work/companion/day19/ufw-lab.sh /work/companion/day21/ransom-sim.sh; do shellcheck -x "$f" && ok "shellcheck $(basename "$f")" || bad "shellcheck $f"; done
echo "-- /etc/apt/apt.conf.d/20auto-upgrades after package install:"; cat /etc/apt/apt.conf.d/20auto-upgrades 2>/dev/null || echo "(file absent)"
echo "-- allowed origins (first lines of 50unattended-upgrades):"; grep -A6 'Allowed-Origins' /etc/apt/apt.conf.d/50unattended-upgrades | head -9
unattended-upgrade --dry-run --debug >/tmp/uu.out 2>&1; rc=$?
tail -4 /tmp/uu.out
[ $rc -eq 0 ] && ok "unattended-upgrade --dry-run exits 0" || bad "dry-run rc=$rc"
DRY_RUN=1 bash /work/companion/day19/ufw-lab.sh >/tmp/u.out 2>&1 && grep -q "ufw allow 22/tcp" /tmp/u.out && ! grep -q "allow 53" /tmp/u.out && ok "ufw-lab dry-run: SSH allowed, port 53 not opened" || bad "ufw dry-run"
mkdir -p /srv/data && bash /work/companion/day03/make-sample-data.sh /srv/data >/dev/null 2>&1
bash /work/companion/day21/ransom-sim.sh simulate >/tmp/r.out 2>&1 && ok "ransom-sim simulate runs" || { bad "ransom-sim"; cat /tmp/r.out; }
[ "$(find /srv/data -name '*.locked' | wc -l)" -eq 3 ] && ok "exactly 3 files renamed to .locked" || bad "locked count"
[ -f /srv/data/README_RESTORE_FILES.txt ] && ok "note created" || bad "note"
bash /work/companion/day21/ransom-sim.sh bogus >/dev/null 2>&1 && bad "bogus arg" || ok "bogus argument rejected"
echo; echo "SUMMARY: pass=$pass fail=$fail"; [ $fail -eq 0 ]
