#!/usr/bin/env bash
# Day 22: a small, readable health report. Appends one block per run to a log file.
# Shows the idea of a robust script: strict mode, required values checked explicitly, one function per job.
#
# Usage:  ./health-report.sh                 # prints the report and appends it to ~/health-report.log
#         LOG=/tmp/h.log ./health-report.sh  # another log location
set -euo pipefail

LOG="${LOG:-$HOME/health-report.log}"
: "${LOG:?LOG must not be empty}"
# set -u only catches variables that are UNSET. Empty values need an explicit check like the line above
# (":?" fails when the variable is unset OR empty).

section() { printf '\n== %s ==\n' "$1"; }

report() {
  printf 'Health report for %s at %s\n' "$(hostname)" "$(date -Is)"
  section "Load and uptime"
  uptime
  printf 'cores: %s\n' "$(nproc)"
  section "Memory"
  free -h
  section "Disk"
  df -hP -x tmpfs -x devtmpfs -x squashfs -x overlay
  section "Failed systemd units"
  systemctl --failed --no-legend 2>/dev/null || echo "(systemctl not available)"
  section "Listening ports"
  if command -v ss >/dev/null; then ss -tuln | head -15; else echo "(ss not installed)"; fi
}

report | tee -a "$LOG"
echo "Appended to $LOG"
