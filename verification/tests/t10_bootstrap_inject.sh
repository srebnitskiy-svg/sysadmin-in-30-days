#!/usr/bin/env bash
# bootstrap-srv-linux.sh and inject-failure.sh in an isolated container (systemctl replaced by a logging stub).
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq shellcheck >/dev/null 2>&1
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
for f in /work/companion/rebuild/bootstrap-srv-linux.sh /work/companion/day29/inject-failure.sh; do shellcheck -x "$f" && ok "shellcheck $(basename $f)" || bad "shellcheck $f"; done
# stub systemctl
cat > /usr/local/bin/systemctl <<'STUB'
#!/bin/sh
echo "systemctl $*" >> /tmp/systemctl.log
exit 0
STUB
chmod +x /usr/local/bin/systemctl
cp -r /work/companion /tmp/companion
bash /tmp/companion/rebuild/bootstrap-srv-linux.sh >/tmp/boot.out 2>&1 && ok "bootstrap runs to the end" || { bad "bootstrap"; tail -8 /tmp/boot.out; }
[ -f /var/www/lab/index.html ] && ok "site page installed" || bad "site page"
[ -L /etc/nginx/sites-enabled/lab ] && [ ! -e /etc/nginx/sites-enabled/default ] && ok "nginx site enabled, default removed" || bad "nginx site wiring"
nginx -t >/dev/null 2>&1 && ok "nginx -t passes after bootstrap" || bad "nginx -t"
[ -f /etc/dnsmasq.d/lab.conf ] && grep -q "except-interface=lo" /etc/dnsmasq.d/lab.conf && ok "dnsmasq lab.conf installed" || bad "dnsmasq conf"
AFTER_AD=1 bash /tmp/companion/rebuild/bootstrap-srv-linux.sh >/dev/null 2>&1; grep -q "port=0" /etc/dnsmasq.d/lab.conf && ok "AFTER_AD=1 installs the after-AD config" || bad "AFTER_AD"
command -v restic ansible >/dev/null && ok "restic and ansible installed" || bad "packages"
bash /tmp/companion/rebuild/bootstrap-srv-linux.sh >/dev/null 2>&1 && ok "bootstrap is repeatable" || bad "second run"
# inject-failure
S=/tmp/companion/day29/inject-failure.sh
bash /tmp/companion/day03/make-sample-data.sh /srv/data >/dev/null 2>&1 || { mkdir -p /srv/data; }
bash /tmp/companion/day03/make-sample-data.sh /srv/data >/dev/null 2>&1; 
n1=$(find /srv/data -type f | wc -l)
bash $S data >/dev/null 2>&1 && n2=$(find /srv/data -type f | wc -l) && [ "$n2" -eq $((n1-1)) ] && [ -f /var/tmp/capstone-deleted-file.original ] && ok "data failure removes exactly one file and keeps the original copy" || bad "data failure ($n1 -> ${n2:-?})"
bash $S web >/dev/null 2>&1 && grep -q "systemctl stop labweb" /tmp/systemctl.log && ok "web failure calls systemctl stop labweb" || bad "web failure"
mkdir -p /var/tmp && mount -t tmpfs -o size=300m tmpfs /var/tmp 2>/dev/null && ok "tmpfs mounted on /var/tmp for the disk test" || bad "could not mount tmpfs (needs --cap-add SYS_ADMIN)"
bash $S disk 85 >/tmp/d.out 2>&1; pct=$(df -P /var/tmp | awk 'NR==2 {gsub("%","",$5); print $5}')
[ "$pct" -ge 84 ] && [ "$pct" -le 87 ] && ok "disk failure raised usage to ${pct}% (target 85%)" || { bad "disk failure usage ${pct}%"; cat /tmp/d.out; }
bash $S disk 20 >/dev/null 2>&1 && bad "disk percent 20 should be rejected" || ok "disk percent out of range rejected"
bash $S disk abc >/dev/null 2>&1 && bad "disk percent abc should be rejected" || ok "disk percent text rejected"
bash $S undo >/dev/null 2>&1 && [ ! -e /var/tmp/capstone-filler.bin ] && ok "undo removes filler" || bad "undo"
bash $S bogus >/dev/null 2>&1 && bad "bad argument should fail" || ok "bad argument rejected"
echo; echo "SUMMARY: pass=$pass fail=$fail"; [ $fail -eq 0 ]
