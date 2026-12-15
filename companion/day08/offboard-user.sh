#!/usr/bin/env bash
# Day 8: end a Linux user's access in a way that ALSO stops SSH-key logins.
#
# `passwd -l` alone only locks the PASSWORD. The Ubuntu passwd(1) manual says the user may
# still log in with another authentication token, for example an SSH key. So we also:
#   * expire the account            (usermod --expiredate 1)
#   * replace the login shell       (nologin)
#   * park the authorized_keys file (so keys cannot be used even if the account is re-enabled by mistake)
#   * archive the home directory
#
# Usage:   sudo ./offboard-user.sh USERNAME             # does it
#          sudo DRY_RUN=1 ./offboard-user.sh USERNAME   # only prints what it would do
set -euo pipefail

user="${1:-}"
: "${user:?Usage: offboard-user.sh USERNAME}"
DRY_RUN="${DRY_RUN:-0}"
ARCHIVE_DIR="${ARCHIVE_DIR:-/var/backups/offboarded}"

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo." >&2
  exit 1
fi
if ! id "$user" >/dev/null 2>&1; then
  echo "No such user: $user" >&2
  exit 1
fi
uid="$(id -u "$user")"
if (( uid < 1000 )); then
  echo "Refusing to touch system account $user (uid $uid)." >&2
  exit 1
fi
if [[ "$user" == "${SUDO_USER:-}" ]]; then
  echo "Refusing to offboard the account you are using ($user)." >&2
  exit 1
fi

home="$(getent passwd "$user" | cut -d: -f6)"

run() {
  if [[ "$DRY_RUN" == "1" ]]; then
    echo "[dry-run] $*"
  else
    echo "+ $*"
    "$@"
  fi
}

run usermod --expiredate 1 "$user"
run passwd -l "$user"
run usermod --shell /usr/sbin/nologin "$user"

if [[ -f "$home/.ssh/authorized_keys" ]]; then
  run mv "$home/.ssh/authorized_keys" "$home/.ssh/authorized_keys.disabled"
fi

# End running sessions of that user (they keep working otherwise).
if [[ "$DRY_RUN" == "1" ]]; then
  echo "[dry-run] pkill -KILL -u $user"
else
  pkill -KILL -u "$user" 2>/dev/null || true
fi

run mkdir -p "$ARCHIVE_DIR"
stamp="$(date +%Y%m%d-%H%M%S)"
run tar -czf "$ARCHIVE_DIR/${user}-${stamp}.tar.gz" -C "$(dirname "$home")" "$(basename "$home")"

echo "Done. Check with: chage -l $user ; getent passwd $user ; ls -l $ARCHIVE_DIR"
