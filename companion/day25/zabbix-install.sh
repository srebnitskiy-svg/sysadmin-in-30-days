#!/usr/bin/env bash
# Day 25: Zabbix 7.0 LTS server + web frontend + agent 2 on Ubuntu Server 24.04 (PostgreSQL + nginx).
# Follows the Zabbix package installation scheme; the web UI listens on port 8081 so it does not
# collide with the lab website on port 80 (Day 9).
#
# The database password may contain ANY printable characters (including ' & / \ and spaces). It is passed to
# PostgreSQL as a psql variable (never pasted into SQL text) and written to the config with printf (never through sed).
# Re-running the script is safe: the role password and the config line are brought in line with the password you give.
# A password containing a newline is rejected.
#
# Run as root (sudo) on srv-linux. Needs internet (the NAT Network provides it).
# Usage:  sudo ZBX_DB_PASSWORD='choose-a-lab-password' ./zabbix-install.sh
set -euo pipefail

: "${ZBX_DB_PASSWORD:?Set ZBX_DB_PASSWORD to a password for the Zabbix database user}"
if [[ "$ZBX_DB_PASSWORD" == *$'\n'* || "$ZBX_DB_PASSWORD" == *$'\r'* ]]; then
  echo "The password must not contain a line break." >&2
  exit 1
fi
if [[ $EUID -ne 0 ]]; then echo "Run with sudo." >&2; exit 1; fi
if ! grep -q 'VERSION_ID="24.04"' /etc/os-release; then
  echo "This script was written for Ubuntu 24.04. For another release pick the matching package on zabbix.com/download." >&2
  exit 1
fi
export DEBIAN_FRONTEND=noninteractive

REL_URL="https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu24.04_all.deb"
cd /tmp
wget -q -O zabbix-release.deb "$REL_URL"
dpkg -i zabbix-release.deb
apt-get update -qq

apt-get install -y postgresql
apt-get install -y zabbix-server-pgsql zabbix-frontend-php php8.3-pgsql zabbix-nginx-conf zabbix-sql-scripts zabbix-agent2

pg() { runuser -u postgres -- psql -v ON_ERROR_STOP=1 -v "pw=${ZBX_DB_PASSWORD}" -tA "$@"; }

# Role: create it if missing, otherwise just set the password (so a re-run with a new password stays consistent).
if [[ "$(pg -c "SELECT 1 FROM pg_roles WHERE rolname='zabbix'")" == "1" ]]; then
  printf '%s\n' "ALTER ROLE zabbix PASSWORD :'pw'" | pg
else
  printf '%s\n' "CREATE ROLE zabbix LOGIN PASSWORD :'pw'" | pg
fi
if [[ "$(pg -c "SELECT 1 FROM pg_database WHERE datname='zabbix'")" != "1" ]]; then
  runuser -u postgres -- createdb -O zabbix -E Unicode -T template0 zabbix
fi

# Import the initial schema once (skip when it already exists)
if [[ "$(pg -d zabbix -c "SELECT to_regclass('public.users')")" != "users" ]]; then
  zcat /usr/share/zabbix-sql-scripts/postgresql/server.sql.gz | PGPASSWORD="${ZBX_DB_PASSWORD}" psql -h 127.0.0.1 -U zabbix -d zabbix -q
fi

# Server configuration: drop any old (commented or active) DBPassword/DBHost lines, then append ours verbatim.
conf=/etc/zabbix/zabbix_server.conf
tmp="$(mktemp)"
grep -Ev '^[#[:space:]]*(DBPassword|DBHost)=' "$conf" > "$tmp" || true
{ cat "$tmp"; printf 'DBHost=127.0.0.1\n'; printf 'DBPassword=%s\n' "$ZBX_DB_PASSWORD"; } > "$conf"
rm -f "$tmp"
chown root:zabbix "$conf"; chmod 640 "$conf"

# nginx: listen on 8081 (port 80 belongs to the lab site). Fixed text only, no user data.
sed -i -E 's/^#?[[:space:]]*listen[[:space:]]+(8080|8081);/        listen 8081;/' /etc/zabbix/nginx.conf

systemctl restart zabbix-server zabbix-agent2 nginx php8.3-fpm
systemctl enable zabbix-server zabbix-agent2 nginx php8.3-fpm

echo "Zabbix installed. Open http://localhost:8081 from the host (port forward) and finish the web wizard."
echo "Database host in the wizard: 127.0.0.1, database zabbix, user zabbix, the password you passed in."
echo "Default first login after the wizard: Admin / zabbix  -> CHANGE THE PASSWORD immediately."
