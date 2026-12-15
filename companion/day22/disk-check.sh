#!/usr/bin/env bash
# Day 22: report filesystem usage and fail (exit 1) when a threshold is crossed.
# Usable from cron or from a monitoring item. Prints one line per filesystem.
#
# Usage:  ./disk-check.sh [THRESHOLD_PERCENT]       default 80
set -euo pipefail

threshold="${1:-80}"

if ! [[ "$threshold" =~ ^[0-9]+$ ]] || (( threshold < 1 || threshold > 100 )); then
  echo "Threshold must be a whole number from 1 to 100, got: '$threshold'" >&2
  exit 2
fi

status=0
# -P gives stable POSIX output; skip pseudo filesystems.
while read -r fs _ _ _ pct mount; do
  usage="${pct%\%}"
  [[ "$usage" =~ ^[0-9]+$ ]] || continue
  if (( usage >= threshold )); then
    echo "WARNING  ${mount} (${fs}) is ${usage}% full (threshold ${threshold}%)"
    status=1
  else
    echo "ok       ${mount} (${fs}) ${usage}%"
  fi
done < <(df -P -x tmpfs -x devtmpfs -x squashfs -x overlay | tail -n +2)

exit "$status"
