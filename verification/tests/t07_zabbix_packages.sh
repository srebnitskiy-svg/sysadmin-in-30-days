#!/usr/bin/env bash
# Checks that the Zabbix 7.0 LTS repo, package names, DB schema import and a server+agent start work on Ubuntu 24.04.
# systemd is not available in a plain container, so services are started by hand. Frontend wizard is NOT tested.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq wget ca-certificates >/dev/null 2>&1
cd /tmp
wget -q -O zr.deb "https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu24.04_all.deb" && echo "PASS release package downloaded" || { echo "FAIL release package"; exit 1; }
dpkg -i zr.deb >/dev/null 2>&1; apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq postgresql >/dev/null 2>&1
apt-get install -y -qq zabbix-server-pgsql zabbix-frontend-php php8.3-pgsql zabbix-nginx-conf zabbix-sql-scripts zabbix-agent2 >/tmp/apt.out 2>&1 && echo "PASS all packages install" || { echo "FAIL package install"; tail -5 /tmp/apt.out; exit 1; }
dpkg -l | awk '/zabbix-(server-pgsql|agent2|frontend-php|nginx-conf)/{print "   " $2, $3}'
pg_ctlcluster "$(ls /etc/postgresql)" main start && echo "PASS postgres started"
sleep 3
runuser -u postgres -- psql -c "CREATE ROLE zabbix LOGIN PASSWORD 'labpass'" >/dev/null && echo "PASS role created"
runuser -u postgres -- createdb -O zabbix -E Unicode -T template0 zabbix && echo "PASS database created"
zcat /usr/share/zabbix-sql-scripts/postgresql/server.sql.gz | PGPASSWORD=labpass psql -h 127.0.0.1 -U zabbix -d zabbix -q >/tmp/imp.out 2>&1 && echo "PASS schema imported" || { echo "FAIL schema import"; tail -5 /tmp/imp.out; }
sed -i "s/^# DBPassword=.*/DBPassword=labpass/" /etc/zabbix/zabbix_server.conf
sed -i 's/^# DBHost=.*/DBHost=127.0.0.1/' /etc/zabbix/zabbix_server.conf
echo "-- nginx.conf listen lines in package default:"; grep -n "listen\|server_name" /etc/zabbix/nginx.conf
sed -i 's/^#\s*listen\s*8080;/        listen 8081;/' /etc/zabbix/nginx.conf
sed -i 's/^\s*listen\s*8080;/        listen 8081;/' /etc/zabbix/nginx.conf
echo "-- after sed:"; grep -n "listen" /etc/zabbix/nginx.conf
nginx -t >/tmp/n.out 2>&1 && echo "PASS nginx -t with zabbix conf" || { echo "FAIL nginx -t"; cat /tmp/n.out; }
mkdir -p /run/zabbix && chown zabbix:zabbix /run/zabbix
( zabbix_server -c /etc/zabbix/zabbix_server.conf >/dev/null 2>&1 ) ; sleep 8
grep -E "server #0 started|current database version|Zabbix Server" /var/log/zabbix/zabbix_server.log | head -4
grep -q "server #0 started" /var/log/zabbix/zabbix_server.log && echo "PASS zabbix_server started" || { echo "FAIL zabbix_server"; tail -8 /var/log/zabbix/zabbix_server.log; }
( zabbix_agent2 -c /etc/zabbix/zabbix_agent2.conf >/dev/null 2>&1 & ); sleep 5
zabbix_agent2 -c /etc/zabbix/zabbix_agent2.conf -t agent.ping 2>&1 | tail -2
zabbix_agent2 -c /etc/zabbix/zabbix_agent2.conf -t 'vfs.fs.size[/,pused]' 2>&1 | tail -1
zabbix_agent2 -c /etc/zabbix/zabbix_agent2.conf -t 'net.tcp.service[http,127.0.0.1,80]' 2>&1 | tail -1
