#!/usr/bin/env bash
# Inspect the freshly imported Zabbix 7.0 database for default host/templates/triggers (no UI needed).
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq wget ca-certificates >/dev/null 2>&1
cd /tmp; wget -q -O zr.deb "https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu24.04_all.deb"; dpkg -i zr.deb >/dev/null 2>&1; apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq postgresql >/dev/null 2>&1; apt-get install -y -qq zabbix-sql-scripts 2>&1 | tail -3
pg_ctlcluster "$(ls /etc/postgresql)" main start; sleep 3
runuser -u postgres -- createdb zabbix
zcat /usr/share/zabbix-sql-scripts/postgresql/server.sql.gz | runuser -u postgres -- psql -d zabbix -q >/dev/null 2>&1
q() { runuser -u postgres -- psql -d zabbix -tA -c "$1"; }
echo "--- hosts (host|status 0=enabled|flags):"; q "select host,status,flags from hosts where flags=0 and status in (0,1) and host not like '%template%' order by 1 limit 5"
echo "--- templates linked to host 'Zabbix server':"; q "select t.host from hosts_templates ht join hosts h on h.hostid=ht.hostid join hosts t on t.hostid=ht.templateid where h.host='Zabbix server'"
echo "--- interfaces of 'Zabbix server':"; q "select i.ip,i.port,i.type from interface i join hosts h on h.hostid=i.hostid where h.host='Zabbix server'"
echo "--- 'Linux by Zabbix agent' filesystem triggers:"; q "select distinct t.description from triggers t join functions f on f.triggerid=t.triggerid join items i on i.itemid=f.itemid join hosts h on h.hostid=i.hostid where h.host='Linux by Zabbix agent' and t.description ilike '%space%' order by 1"
echo "--- macros of that template related to FS:"; q "select macro,value from hostmacro m join hosts h on h.hostid=m.hostid where h.host='Linux by Zabbix agent' and macro like '%VFS.FS.PUSED%' order by 1"
echo "--- default admin user:"; q "select username from users where username='Admin'"
