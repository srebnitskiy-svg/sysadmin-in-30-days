#!/usr/bin/env bash
# Day 16: prove that the latest snapshot can be restored AND matches the live data.
# Restores into a scratch directory (never over the live data) and compares with diff.
#
# Usage: sudo -E ./restore-test.sh
set -euo pipefail

: "${RESTIC_REPOSITORY:?set RESTIC_REPOSITORY}"
: "${RESTIC_PASSWORD_FILE:?set RESTIC_PASSWORD_FILE}"
SRC="${SRC:-/srv/data}"
TARGET="$(mktemp -d /var/tmp/restore-test.XXXXXX)"
trap 'rm -rf -- "$TARGET"' EXIT

echo "Restoring latest snapshot of $SRC into $TARGET ..."
start=$(date +%s)
restic restore latest --tag lab --path "$SRC" --target "$TARGET"
elapsed=$(( $(date +%s) - start ))

echo "Comparing restored files with the live data ..."
if diff -r "$SRC" "$TARGET$SRC"; then
  echo "RESULT: identical. Restore time: ${elapsed}s. Write this number in your drill log."
else
  echo "RESULT: DIFFERENCES FOUND (expected only if files changed after the last backup)." >&2
  exit 3
fi
