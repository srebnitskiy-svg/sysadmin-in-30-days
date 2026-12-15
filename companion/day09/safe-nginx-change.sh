#!/usr/bin/env bash
# Day 9: the safe way to change an nginx configuration file.
#
#   1. keep a copy of the working file
#   2. you edit the file (EDITOR may contain arguments, e.g. EDITOR="nano -w")
#   3. nginx -t   (syntax and basic file checks; it does NOT catch everything, e.g. a port already in use)
#   4. reload     (old workers finish current requests; if the new config is rejected,
#                  nginx keeps running with the old one)
#   5. if the editor fails, the test fails, or the reload fails: restore the copy
#
# Usage: sudo ./safe-nginx-change.sh /etc/nginx/sites-available/lab
# Exit codes: 0 changed and reloaded; 1 restored (nothing changed); 2 bad usage.
set -euo pipefail

file="${1:-}"
if [[ -z "$file" ]]; then echo "Usage: safe-nginx-change.sh /path/to/nginx/config/file" >&2; exit 2; fi
[[ -f "$file" ]] || { echo "Not a file: $file" >&2; exit 2; }

backup="${file}.bak.$(date +%Y%m%d-%H%M%S)"
cp -p -- "$file" "$backup"
echo "Backup: $backup"

restore() {
  cp -p -- "$backup" "$file"
  echo "Restored the previous file from $backup." >&2
}
# Restore on Ctrl+C or termination too.
trap 'restore; exit 1' INT TERM

# EDITOR may be a command with arguments; split it into words.
read -r -a editor_cmd <<<"${EDITOR:-nano}"

if ! "${editor_cmd[@]}" "$file"; then
  echo "The editor exited with an error." >&2
  restore
  exit 1
fi

if ! nginx -t; then
  echo "nginx -t FAILED. nginx was not touched." >&2
  restore
  exit 1
fi

if ! systemctl reload nginx; then
  echo "systemctl reload failed. Restoring the old file and trying to reload it." >&2
  restore
  nginx -t && systemctl reload nginx || echo "WARNING: the old configuration could not be reloaded either; check 'systemctl status nginx'." >&2
  exit 1
fi

echo "Reloaded. Verify:  curl -sI http://localhost | head -1"
