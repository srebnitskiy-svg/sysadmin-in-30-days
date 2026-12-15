#!/usr/bin/env bash
# Regression tests for the defects found in the deep review (F01-F08) and their fixes.
# Runs in an isolated ubuntu:24.04 container. Stubs: systemctl, ufw, VBoxManage. No host changes.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq shellcheck nginx at postgresql wget ca-certificates curl >/dev/null 2>&1
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
C=/work/companion

echo "== shellcheck on changed scripts"
for f in $C/day09/safe-nginx-change.sh $C/day19/ufw-lab.sh $C/day25/zabbix-install.sh $C/day29/inject-failure.sh $C/lab/create-natnetwork.sh; do
  shellcheck -x "$f" && ok "shellcheck $(basename "$f")" || bad "shellcheck $f"
done

echo "== F05 safe-nginx-change.sh with fake editors"
mkdir -p /var/www/lab; echo ok > /var/www/lab/index.html
rm -f /etc/nginx/sites-enabled/default
cp $C/day09/lab-site.conf /etc/nginx/sites-available/lab; ln -sf /etc/nginx/sites-available/lab /etc/nginx/sites-enabled/lab
cat > /usr/local/bin/systemctl <<'STUB'
#!/bin/sh
echo "systemctl $*" >> /tmp/systemctl.log
case "$*" in
  "reload nginx") kill -HUP "$(cat /run/nginx.pid)"; exit $? ;;
  "is-active --quiet atd") [ -f /tmp/atd-up ]; exit $? ;;
esac
exit 0
STUB
chmod +x /usr/local/bin/systemctl
nginx; sleep 1
code() { curl -s -o /dev/null -w '%{http_code}' http://localhost/; }
cp /etc/nginx/sites-available/lab /tmp/lab.orig
cat > /usr/local/bin/ed-bad-exit1 <<'ED'
#!/bin/sh
echo "bogus_directive on;" >> "$1"
exit 1
ED
cat > /usr/local/bin/ed-bad-exit0 <<'ED'
#!/bin/sh
echo "bogus_directive on;" >> "$1"
exit 0
ED
cat > /usr/local/bin/ed-args <<'ED'
#!/bin/sh
# usage: ed-args -m TEXT FILE   (appends a harmless comment)
[ "$1" = "-m" ] || exit 9
echo "# $2" >> "$3"
ED
chmod +x /usr/local/bin/ed-*
EDITOR=ed-bad-exit1 bash $C/day09/safe-nginx-change.sh /etc/nginx/sites-available/lab >/dev/null 2>&1; rc=$?
[ $rc -eq 1 ] && cmp -s /etc/nginx/sites-available/lab /tmp/lab.orig && [ "$(code)" = 200 ] && ok "editor exits 1 after writing garbage: file restored byte for byte, site still 200" || bad "editor failure (rc=$rc)"
EDITOR=ed-bad-exit0 bash $C/day09/safe-nginx-change.sh /etc/nginx/sites-available/lab >/dev/null 2>&1; rc=$?
[ $rc -eq 1 ] && cmp -s /etc/nginx/sites-available/lab /tmp/lab.orig && [ "$(code)" = 200 ] && ok "nginx -t failure: file restored, site still 200" || bad "nginx -t failure path (rc=$rc)"
EDITOR="ed-args -m hello-from-args" bash $C/day09/safe-nginx-change.sh /etc/nginx/sites-available/lab >/dev/null 2>&1; rc=$?
[ $rc -eq 0 ] && grep -q "hello-from-args" /etc/nginx/sites-available/lab && grep -q "systemctl reload nginx" /tmp/systemctl.log && ok "EDITOR with arguments works; valid change is reloaded" || bad "EDITOR with arguments (rc=$rc)"
ls /etc/nginx/sites-available/lab.bak.* >/dev/null 2>&1 && ok "backups are kept" || bad "no backup file"
kill -QUIT "$(cat /run/nginx.pid)" 2>/dev/null; sleep 1

echo "== F03 ufw-lab.sh safety net"
mkdir -p /tmp/fakebin
cat > /tmp/fakebin/ufw <<'UFW'
#!/bin/sh
echo "ufw $*" >> /tmp/ufw.log
exit 0
UFW
chmod +x /tmp/fakebin/ufw
rm -f /tmp/ufw.log /tmp/atd-up
PATH=/tmp/fakebin:$PATH bash $C/day19/ufw-lab.sh >/tmp/u1.out 2>&1; rc=$?
[ $rc -ne 0 ] && [ ! -e /tmp/ufw.log ] && ok "atd not running: script stops BEFORE touching the firewall" || bad "atd-down path (rc=$rc, ufw log exists: $([ -e /tmp/ufw.log ] && echo yes || echo no))"
mkdir -p /var/spool/cron/atjobs /var/spool/cron/atspool; atd 2>/dev/null; sleep 1; touch /tmp/atd-up
PATH=/tmp/fakebin:$PATH bash $C/day19/ufw-lab.sh >/tmp/u2.out 2>&1; rc=$?
[ $rc -eq 0 ] && grep -q "ufw --force enable" /tmp/ufw.log && ok "atd running: rules added and firewall enabled" || { bad "happy path (rc=$rc)"; tail -5 /tmp/u2.out; }
[ "$(atq | wc -l)" -ge 1 ] && ok "root sees the safety-net job with atq" || bad "no job in root's queue"
job="$(atq | awk 'NR==1{print $1}')"; at -c "$job" | grep -q "/usr/sbin/ufw disable" && ok "job runs the full path /usr/sbin/ufw disable" || bad "job content"
atrm "$job"; [ "$(atq | wc -l)" -eq 0 ] && ok "atrm removes the job" || bad "atrm"
grep -q "ufw allow 22/tcp" /tmp/ufw.log && ok "SSH allowed before enable" || bad "ssh rule"
[ "$(grep -n 'allow 22/tcp' /tmp/ufw.log | head -1 | cut -d: -f1)" -lt "$(grep -n 'force enable' /tmp/ufw.log | head -1 | cut -d: -f1)" ] && ok "allow rule precedes enable" || bad "rule order"

echo "== F02 zabbix-install.sh password handling (real packages, stub systemctl)"
pg_ctlcluster "$(ls /etc/postgresql)" main start; sleep 3
> /tmp/systemctl.log
run_inst() { ZBX_DB_PASSWORD="$1" bash $C/day25/zabbix-install.sh >/tmp/zi.out 2>&1; }
check_pw() {
  local pw="$1"
  PGPASSWORD="$pw" psql -h 127.0.0.1 -U zabbix -d zabbix -tAc "select 1" 2>/dev/null | grep -qx 1 && ok "database login works with: $2" || bad "database login with: $2"
  grep -Fxq "DBPassword=$pw" /etc/zabbix/zabbix_server.conf && ok "config holds the exact password: $2" || bad "config line for: $2"
  [ "$(grep -c '^DBPassword=' /etc/zabbix/zabbix_server.conf)" -eq 1 ] && ok "exactly one DBPassword line: $2" || bad "DBPassword line count: $2"
}
pw1="O'Brien-review 1"
run_inst "$pw1" && ok "install runs with an apostrophe and a space in the password" || { bad "install 1"; tail -8 /tmp/zi.out; }
check_pw "$pw1" "apostrophe+space"
pw2='a&b/c\d$e`f"g'
run_inst "$pw2" && ok "re-run with & / \\ \$ backtick and double quote" || { bad "install 2"; tail -8 /tmp/zi.out; }
check_pw "$pw2" "special characters"
PGPASSWORD="$pw1" psql -h 127.0.0.1 -U zabbix -d zabbix -tAc "select 1" >/dev/null 2>&1 && bad "old password still accepted after re-run" || ok "old password no longer accepted after re-run"
run_inst $'line1\nline2' && bad "newline password should be rejected" || ok "password with a line break is rejected"
grep -q "listen 8081" /etc/zabbix/nginx.conf && ok "nginx listens on 8081" || bad "nginx listen line"
[ "$(grep -c 'listen' /etc/zabbix/nginx.conf)" -eq 1 ] && ok "single listen line in zabbix nginx.conf" || bad "listen count"
nginx -t >/dev/null 2>&1 && ok "nginx -t passes with the Zabbix config" || bad "nginx -t"
[ "$(stat -c '%a' /etc/zabbix/zabbix_server.conf)" = 640 ] && ok "zabbix_server.conf is mode 640" || bad "conf mode"

echo "== F01 inject-failure.sh web option leaves nginx alone"
> /tmp/systemctl.log
bash $C/day29/inject-failure.sh web >/dev/null 2>&1; grep -q "systemctl stop labweb" /tmp/systemctl.log && ! grep -q "stop nginx" /tmp/systemctl.log && ok "web failure stops labweb, not nginx" || bad "web failure"
bash $C/day29/inject-failure.sh undo >/dev/null 2>&1; grep -q "systemctl start labweb" /tmp/systemctl.log && ok "undo starts labweb" || bad "undo"
bash $C/day29/inject-failure.sh nginx >/dev/null 2>&1 && bad "old 'nginx' option should be gone" || ok "old 'nginx' option is rejected"

echo "== F08 create-natnetwork.sh against a stub VBoxManage (output format as in the VirtualBox manual; unverified against a real install)"
cat > /usr/local/bin/VBoxManage <<'VB'
#!/bin/bash
S=/tmp/vbox.state
echo "VBoxManage $*" >> /tmp/vbox.calls
case "$1 $2" in
  "list natnetworks")
    [ -f $S ] || exit 0
    . $S
    echo "NetworkName:    labnet"; echo "IP:             10.30.0.1"; echo "Network:        $NET"
    echo "IPv6 Enabled:   No"; echo "IPv6 Prefix:    fd17:625c:f037:2::/64"; echo "DHCP Enabled:   $DHCP"; echo "Enabled:        Yes"
    echo "loopback mappings (ipv4)"; echo "        127.0.0.1=2"; echo "Port-forwarding (ipv4)"
    for r in $RULES; do echo "        $r"; done ;;
  "natnetwork add") printf 'NET=10.30.0.0/24\nDHCP=No\nRULES=""\n' > $S ;;
  "natnetwork modify")
    . $S
    shift 2
    while [ $# -gt 0 ]; do
      case "$1" in
        --dhcp) DHCP=$([ "$2" = on ] && echo Yes || echo No); shift 2 ;;
        --port-forward-4) RULES="$RULES $2"; shift 2 ;;
        *) shift ;;
      esac
    done
    printf 'NET=%s\nDHCP=%s\nRULES="%s"\n' "$NET" "$DHCP" "$RULES" > $S ;;
esac
exit 0
VB
chmod +x /usr/local/bin/VBoxManage
rm -f /tmp/vbox.state /tmp/vbox.calls
bash $C/lab/create-natnetwork.sh >/tmp/n1.out 2>&1; rc=$?
[ $rc -eq 0 ] && grep -q "natnetwork add" /tmp/vbox.calls && [ "$(grep -c port-forward-4 /tmp/vbox.calls)" -eq 3 ] && ok "clean run: network created, three forwards added" || { bad "clean run (rc=$rc)"; tail -5 /tmp/n1.out; }
> /tmp/vbox.calls
bash $C/lab/create-natnetwork.sh >/tmp/n2.out 2>&1; rc=$?
[ $rc -eq 0 ] && ! grep -q "natnetwork add\|natnetwork modify" /tmp/vbox.calls && ok "second run changes nothing (idempotent)" || bad "second run (rc=$rc)"
sed -i 's/^DHCP=.*/DHCP=Yes/' /tmp/vbox.state; > /tmp/vbox.calls
bash $C/lab/create-natnetwork.sh >/tmp/n3.out 2>&1; rc=$?
[ $rc -eq 0 ] && grep -q "dhcp off" /tmp/vbox.calls && ok "existing network with DHCP on is corrected" || bad "DHCP correction (rc=$rc)"
sed -i 's|^NET=.*|NET=192.168.56.0/24|' /tmp/vbox.state; > /tmp/vbox.calls
bash $C/lab/create-natnetwork.sh >/tmp/n4.out 2>&1; rc=$?
[ $rc -ne 0 ] && ! grep -q "natnetwork modify\|natnetwork remove" /tmp/vbox.calls && grep -q STOP /tmp/n4.out && ok "wrong address range: stops without modifying anything" || bad "wrong range (rc=$rc)"

echo; echo "SUMMARY: pass=$pass fail=$fail"; [ $fail -eq 0 ]
