#!/usr/bin/env bash
# Ansible playbook test (syntax, first run, idempotence, check mode, drift repair) in an isolated container.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq ansible sudo curl >/dev/null 2>&1
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
ansible --version | head -1
useradd -m -s /bin/bash labadmin; echo 'labadmin ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/labadmin
cp -r /work/companion/day24/ansible /home/labadmin/ansible && chown -R labadmin:labadmin /home/labadmin/ansible
run() { su - labadmin -c "cd ~/ansible && $*"; }
run "ansible-playbook site.yml --syntax-check" >/tmp/o 2>&1 && ok "syntax-check" || { bad "syntax-check"; cat /tmp/o; }
run "ansible lab -m ping" >/tmp/o 2>&1 && ok "ping local inventory" || { bad "ping"; cat /tmp/o; }
run "ansible-playbook site.yml" >/tmp/o1 2>&1; tail -4 /tmp/o1
grep -q "failed=0" /tmp/o1 && ok "first run: failed=0" || bad "first run failed"
grep -Eq "changed=[1-9]" /tmp/o1 && ok "first run changed things" || bad "first run should change things"
curl -s http://localhost/ | grep -q "managed by Ansible" && ok "page served after run" || bad "page not served"
run "ansible-playbook site.yml" >/tmp/o2 2>&1; tail -3 /tmp/o2
grep -q "changed=0" /tmp/o2 && grep -q "failed=0" /tmp/o2 && ok "second run: changed=0 (idempotent)" || bad "second run not idempotent"
# drift: stop nginx and edit the page
service nginx stop >/dev/null 2>&1; echo "tampered" > /var/www/lab/index.html
run "ansible-playbook site.yml --check --diff" >/tmp/o3 2>&1; tail -3 /tmp/o3
grep -Eq "changed=[1-9]" /tmp/o3 && ok "check mode reports pending changes" || bad "check mode should report drift"
grep -q tampered /var/www/lab/index.html && ok "check mode did not change the page" || bad "check mode changed the page!"
[ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost/ 2>/dev/null || true)" != "200" ] && ok "check mode did not start nginx" || bad "check mode started nginx"
run "ansible-playbook site.yml" >/tmp/o4 2>&1; grep -q "failed=0" /tmp/o4 && ok "repair run failed=0" || bad "repair failed"
curl -s http://localhost/ | grep -q "managed by Ansible" && ok "drift repaired" || bad "drift not repaired"
echo; echo "SUMMARY: pass=$pass fail=$fail"; [ "$fail" -eq 0 ]
