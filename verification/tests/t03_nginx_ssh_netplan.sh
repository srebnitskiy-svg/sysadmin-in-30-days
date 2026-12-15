#!/usr/bin/env bash
# nginx reload/restart behaviour, SSH lock-vs-expire behaviour, sshd drop-in syntax, netplan syntax.
# Runs in an isolated ubuntu:24.04 container. No host changes.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq nginx curl openssh-server openssh-client netplan.io ufw >/dev/null 2>&1
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
echo "versions: $(nginx -v 2>&1) | $(sshd -V 2>&1 | head -1) | $(dpkg -s netplan.io | grep ^Version)"

echo "== nginx"
# also record: does `nginx -s reload` itself refuse when the config is broken?
mkdir -p /var/www/lab; cp /work/companion/day09/index.html /var/www/lab/index.html
rm -f /etc/nginx/sites-enabled/default
cp /work/companion/day09/lab-site.conf /etc/nginx/sites-available/lab
ln -sf /etc/nginx/sites-available/lab /etc/nginx/sites-enabled/lab
nginx -t >/dev/null 2>&1 && ok "nginx -t on companion config" || bad "nginx -t on companion config"
nginx; sleep 1
[ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost/)" = "200" ] && ok "site served (200)" || bad "site served"
curl -s http://localhost/ | grep -q "srv-linux is alive" && ok "page content correct" || bad "page content"
cp /etc/nginx/sites-available/lab /tmp/lab.good
sed -i 's/index index.html;/index index.html;;; oops/' /etc/nginx/sites-available/lab
sed -i 's/listen 80 default_server;/listen 80 default_server;\n    bogus_directive on;/' /etc/nginx/sites-available/lab
nginx -t >/tmp/t.out 2>&1 && bad "nginx -t should FAIL on broken config" || { ok "nginx -t fails on broken config"; head -2 /tmp/t.out; }
nginx -s reload >/tmp/r.out 2>&1 && bad "reload should report an error" || { ok "reload with broken config returns an error"; head -2 /tmp/r.out; }
sleep 1
[ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost/)" = "200" ] && ok "OLD config keeps serving after rejected reload" || bad "old config should keep serving"
# NOTE: "nginx -s quit" itself loads the config first, so with a broken config it fails and sends nothing.
# systemd stops nginx via the PID file; we do the same with kill.
kill -QUIT "$(cat /run/nginx.pid)"; sleep 2
nginx >/tmp/s.out 2>&1 && bad "starting with broken config should fail" || { ok "start/restart with broken config FAILS (service would be down)"; head -2 /tmp/s.out; }
[ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost/ || true)" != "200" ] && ok "site is DOWN after restart with broken config" || bad "site should be down"
cp /tmp/lab.good /etc/nginx/sites-available/lab
nginx -t >/dev/null 2>&1 && nginx && sleep 1 && [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost/)" = "200" ] && ok "restored config works again" || bad "restore"
kill -QUIT "$(cat /run/nginx.pid)" 2>/dev/null; sleep 1

echo "== sshd syntax + effective values"
mkdir -p /run/sshd /etc/ssh/sshd_config.d
cp /work/companion/day10/10-lab.conf /etc/ssh/sshd_config.d/10-lab.conf
sshd -t && ok "sshd -t accepts 10-lab.conf" || bad "sshd -t"
eff="$(sshd -T)"; echo "$eff" | grep -E "^(passwordauthentication|permitrootlogin|pubkeyauthentication|kbdinteractiveauthentication) " | tr "
" " "; echo
grep -q "^passwordauthentication no" <<<"$eff" && ok "effective: passwordauthentication no" || bad "effective passwordauthentication"
grep -q "^permitrootlogin no" <<<"$eff" && ok "effective: permitrootlogin no" || bad "effective permitrootlogin"

echo "== passwd -l vs expiredate with a real sshd (key login)"
rm -f /etc/ssh/sshd_config.d/10-lab.conf
useradd -m -s /bin/bash bob
ssh-keygen -q -t ed25519 -N '' -f /tmp/bobkey
mkdir -p /home/bob/.ssh && cp /tmp/bobkey.pub /home/bob/.ssh/authorized_keys && chown -R bob:bob /home/bob/.ssh && chmod 700 /home/bob/.ssh && chmod 600 /home/bob/.ssh/authorized_keys
ssh-keygen -A >/dev/null 2>&1
/usr/sbin/sshd -p 2222 -o UsePAM=yes -o PasswordAuthentication=no
sleep 1
sshtest() { ssh -p 2222 -i /tmp/bobkey -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o BatchMode=yes -o ConnectTimeout=5 bob@127.0.0.1 'echo LOGIN-OK' 2>/dev/null; }
sshtest | grep -q LOGIN-OK && ok "baseline: key login works" || bad "baseline key login"
passwd -l bob >/dev/null 2>&1
sshtest | grep -q LOGIN-OK && ok "after passwd -l: KEY LOGIN STILL WORKS (lock is not enough)" || bad "after passwd -l key login unexpectedly blocked (document this!)"
usermod --expiredate 1 bob
sshtest | grep -q LOGIN-OK && bad "after expiredate: login should be blocked" || ok "after usermod --expiredate 1: key login BLOCKED"
usermod --expiredate '' bob; usermod -s /usr/sbin/nologin bob
sshtest | grep -q LOGIN-OK && bad "nologin shell should block interactive command" || ok "with nologin shell: command execution blocked"
pkill sshd || true

echo "== netplan generate"
mkdir -p /etc/netplan
cp /work/companion/day02/netplan-lab.yaml /etc/netplan/50-lab.yaml; chmod 600 /etc/netplan/50-lab.yaml
netplan generate >/tmp/n.out 2>&1 && ok "netplan generate accepts netplan-lab.yaml" || { bad "netplan generate"; head -5 /tmp/n.out; }

echo "== ufw dry run (script prints commands only)"
DRY_RUN=1 bash /work/companion/day19/ufw-lab.sh >/tmp/u.out 2>&1 && ok "ufw-lab.sh dry-run prints commands" || bad "ufw-lab.sh dry-run"
grep -c 'dry-run' /tmp/u.out | sed 's/^/     dry-run lines: /'

echo; echo "SUMMARY: pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
