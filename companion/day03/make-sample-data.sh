#!/usr/bin/env bash
# Creates a small, harmless data set under /srv/data for the permission exercises (Day 3)
# and for the backup exercises (Days 15-16). Safe to run twice.
set -euo pipefail

ROOT="${1:-/srv/data}"
case "$ROOT" in
  /srv/data|/tmp/*|/var/tmp/*) ;;
  *) echo "Refusing to write outside /srv/data, /tmp or /var/tmp: $ROOT" >&2; exit 1 ;;
esac

mkdir -p "$ROOT"/{accounting,sales,common}

for dept in accounting sales common; do
  for i in 1 2 3 4 5; do
    f="$ROOT/$dept/${dept}-report-$i.txt"
    if [[ ! -e "$f" ]]; then
      {
        echo "Lab file $i for $dept"
        echo "Created: $(date -u +%FT%TZ)"
        seq 1 200 | sed "s/^/${dept} line /"
      } > "$f"
    fi
  done
done

echo "Created sample data under $ROOT:"
find "$ROOT" -type f | wc -l | sed 's/$/ files/'
du -sh "$ROOT"
