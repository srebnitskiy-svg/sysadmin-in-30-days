# shellcheck shell=bash
# Source this file:   source ~/restic-env.sh
# Lab values. In real life the password file lives somewhere only root can read,
# and a copy of the password lives in your password manager (lose it = lose the backups).
export RESTIC_REPOSITORY=/mnt/backup/restic
export RESTIC_PASSWORD_FILE=/root/.restic-password
