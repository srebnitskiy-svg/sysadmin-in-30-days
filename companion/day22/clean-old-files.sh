#!/usr/bin/env bash
# Day 22: delete files older than N days from ONE allowed directory.
#
# Safety features (each one answers a real way this kind of script goes wrong):
#   * the target directory is a REQUIRED argument; there is no default
#   * it must exist, must be an absolute path, and must sit under an allow-listed prefix
#   * the dangerous short paths (/, /etc, /home ...) are refused explicitly
#   * DRY_RUN defaults to 1: it only LISTS what it would delete. You must opt in with DRY_RUN=0
#   * find is used with -type f and -mtime, never a bare "rm -rf $DIR/*"
#
# Usage:  ./clean-old-files.sh /var/tmp/lab-cleanup 7            # lists only
#         DRY_RUN=0 ./clean-old-files.sh /var/tmp/lab-cleanup 7  # really deletes
set -euo pipefail

dir="${1:-}"
days="${2:-}"
: "${dir:?Usage: clean-old-files.sh DIRECTORY DAYS}"
: "${days:?Usage: clean-old-files.sh DIRECTORY DAYS}"
DRY_RUN="${DRY_RUN:-1}"
ALLOWED_PREFIXES=(/var/tmp /tmp /srv/scratch)

if ! [[ "$days" =~ ^[0-9]+$ ]] || (( days < 1 )); then
  echo "DAYS must be a whole number >= 1" >&2
  exit 2
fi
[[ "$dir" == /* ]]        || { echo "DIRECTORY must be an absolute path: $dir" >&2; exit 2; }
[[ -d "$dir" ]]           || { echo "Not a directory: $dir" >&2; exit 2; }

real="$(realpath -- "$dir")"
case "$real" in
  /|/etc|/etc/*|/home|/home/*|/root|/root/*|/usr|/usr/*|/var|/boot|/boot/*|/bin|/sbin|/lib|/lib64|/srv|/srv/data|/srv/data/*)
    echo "Refusing to clean a protected path: $real" >&2; exit 2 ;;
esac

ok=0
for p in "${ALLOWED_PREFIXES[@]}"; do
  [[ "$real" == "$p"/* ]] && ok=1
done
(( ok == 1 )) || { echo "$real is not under an allowed prefix: ${ALLOWED_PREFIXES[*]}" >&2; exit 2; }

echo "Target: $real   older than: ${days} days   dry-run: ${DRY_RUN}"
if [[ "$DRY_RUN" == "1" ]]; then
  find "$real" -type f -mtime "+${days}" -print
  echo "(dry run - nothing deleted. Use DRY_RUN=0 to delete.)"
else
  find "$real" -type f -mtime "+${days}" -print -delete
fi
