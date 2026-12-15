#!/usr/bin/env bash
# Day 21: a SAFE tabletop simulation of "some files were encrypted". It does not encrypt anything.
# It renames three sample files to *.locked and drops a note, so you can practise the first hour:
# isolate, scope, preserve evidence, restore from backup to a scratch place, compare, replace.
#
# Usage:  sudo ./ransom-sim.sh simulate     # makes the mess in /srv/data
#         sudo ./ransom-sim.sh status       # shows what the mess looks like
# There is no "undo" on purpose: your way back is the restic restore you practised on Day 16.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then echo "Run with sudo." >&2; exit 1; fi
DATA=/srv/data
NOTE="$DATA/README_RESTORE_FILES.txt"

case "${1:-}" in
  simulate)
    [[ -d "$DATA" ]] || { echo "$DATA does not exist." >&2; exit 1; }
    mapfile -t victims < <(find "$DATA" -type f -name '*.txt' ! -name 'README_RESTORE_FILES.txt' | sort | head -3)
    if (( ${#victims[@]} == 0 )); then echo "No sample .txt files to rename." >&2; exit 1; fi
    for f in "${victims[@]}"; do mv -- "$f" "${f}.locked"; done
    cat > "$NOTE" <<'TXT'
THIS IS A TRAINING NOTE. Nothing was encrypted. In a real incident you would NOT contact the sender.
Your files were "locked". Write down the time you found this note and follow your first-hour card.
TXT
    echo "Simulated damage created:"
    find "$DATA" -name '*.locked' -o -name 'README_RESTORE_FILES.txt'
    ;;
  status)
    find "$DATA" -name '*.locked' -o -name 'README_RESTORE_FILES.txt'
    ;;
  *)
    echo "Usage: sudo $0 simulate|status" >&2
    exit 2
    ;;
esac
