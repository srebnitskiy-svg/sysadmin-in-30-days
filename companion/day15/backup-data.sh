#!/usr/bin/env bash
# Days 15-16: back up /srv/data with restic and verify the repository.
#
# Prerequisites (Day 15 lab):  restic installed, a repository initialised, the second
# virtual disk mounted at /mnt/backup, and these variables set (see restic-env.sh):
#   RESTIC_REPOSITORY   RESTIC_PASSWORD_FILE
#
# Usage:  sudo -E ./backup-data.sh               # real backup
#         sudo -E DRY_RUN=1 ./backup-data.sh     # shows what would be saved; writes nothing
set -euo pipefail

: "${RESTIC_REPOSITORY:?set RESTIC_REPOSITORY (see restic-env.sh)}"
: "${RESTIC_PASSWORD_FILE:?set RESTIC_PASSWORD_FILE (see restic-env.sh)}"
SRC="${SRC:-/srv/data}"
DRY_RUN="${DRY_RUN:-0}"

[[ -d "$SRC" ]]                  || { echo "Source directory missing: $SRC" >&2; exit 1; }
[[ -r "$RESTIC_PASSWORD_FILE" ]] || { echo "Cannot read password file: $RESTIC_PASSWORD_FILE" >&2; exit 1; }
command -v restic >/dev/null     || { echo "restic is not installed" >&2; exit 1; }

# A backup repository on a disk that is not mounted would silently fill the system disk.
case "$RESTIC_REPOSITORY" in
  /mnt/backup/*) mountpoint -q /mnt/backup || { echo "/mnt/backup is not mounted - refusing." >&2; exit 1; } ;;
esac

if [[ "$DRY_RUN" == "1" ]]; then
  echo "DRY RUN: nothing will be written."
  restic backup "$SRC" --tag lab --dry-run -v
  exit 0
fi

restic backup "$SRC" --tag lab
restic forget --tag lab --keep-daily 7 --keep-weekly 4 --prune
restic check
echo "Backup finished: $(date -Is)"
