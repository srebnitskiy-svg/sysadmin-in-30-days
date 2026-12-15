#!/usr/bin/env bash
# Day 29: create ONE artificial, reversible failure for the capstone, then run the incident routine on it.
# The failures are deliberately boring, safe, and visible to the monitoring you built on Day 25.
#
# Usage:  sudo ./inject-failure.sh disk [PERCENT] | web | data | undo
#   disk   one big file in /var/tmp that raises the filesystem to PERCENT used (default 85, allowed 50-95)
#   web    stop the lab web service on port 8082 (labweb.service). nginx is NOT stopped, because it also serves
#          the Zabbix web interface and you need that interface to watch the alert.
#   data   delete one sample file from /srv/data (you restore it from restic)
#   undo   remove the filler file and start labweb
set -euo pipefail

if [[ $EUID -ne 0 ]]; then echo "Run with sudo." >&2; exit 1; fi
FILLER=/var/tmp/capstone-filler.bin

case "${1:-}" in
  disk)
    pct="${2:-85}"
    if ! [[ "$pct" =~ ^[0-9]+$ ]] || (( pct < 50 || pct > 95 )); then
      echo "PERCENT must be a whole number from 50 to 95 (default 85)." >&2
      exit 2
    fi
    read -r total_kib used_kib <<<"$(df -Pk /var/tmp | awk 'NR==2 {print $2, $3}')"
    need_kib=$(( total_kib * pct / 100 - used_kib ))
    if (( need_kib <= 0 )); then
      echo "The filesystem is already at or above ${pct}% used. Nothing to do."
      exit 0
    fi
    fallocate -l "${need_kib}K" "$FILLER"
    echo "Created $FILLER (${need_kib} KiB) to push /var/tmp's filesystem to about ${pct}% used."
    df -h /var/tmp
    ;;
  web)
    systemctl stop labweb
    echo "labweb stopped (port 8082). nginx and the Zabbix interface are still running."
    ;;
  data)
    victim="$(find /srv/data -type f -name '*.txt' | sort | head -1)"
    [[ -n "$victim" ]] || { echo "No sample files in /srv/data." >&2; exit 1; }
    cp -p -- "$victim" "/var/tmp/capstone-deleted-file.original"
    rm -- "$victim"
    echo "Deleted $victim (a copy of the original is in /var/tmp for you to compare after the restore)."
    ;;
  undo)
    rm -f "$FILLER"
    systemctl start labweb || true
    echo "Undone: filler removed, labweb started. (A deleted data file must be restored from restic.)"
    ;;
  *)
    echo "Usage: sudo $0 disk [PERCENT]|web|data|undo" >&2
    exit 2
    ;;
esac
