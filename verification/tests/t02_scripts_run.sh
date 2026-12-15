#!/usr/bin/env bash
# Behavioural tests of the bash companion scripts inside an isolated ubuntu:24.04 container.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq shellcheck restic rsync >/dev/null 2>&1
cd /work/companion
pass=0; fail=0
t() { local name="$1"; shift; if "$@" >/tmp/out.txt 2>&1; then echo "PASS $name"; pass=$((pass+1)); else echo "FAIL $name"; sed 's/^/     /' /tmp/out.txt | head -8; fail=$((fail+1)); fi; }
nt() { local name="$1"; shift; if "$@" >/tmp/out.txt 2>&1; then echo "FAIL (expected refusal) $name"; fail=$((fail+1)); else echo "PASS (refused as intended) $name"; pass=$((pass+1)); fi; }

echo "== shellcheck again"
for f in $(find . -name '*.sh'); do t "shellcheck $f" shellcheck -x "$f"; done

echo "== make-sample-data"
t "sample data to /tmp/sd" bash day03/make-sample-data.sh /tmp/sd
nt "sample data refuses /etc" bash day03/make-sample-data.sh /etc/evil
t "sample data count = 15" test "$(find /tmp/sd -type f | wc -l)" -eq 15

echo "== disk-check"
t "disk-check default" bash day22/disk-check.sh
nt "disk-check threshold 1 returns non-zero" bash day22/disk-check.sh 1
nt "disk-check rejects text" bash day22/disk-check.sh abc
nt "disk-check rejects 0" bash day22/disk-check.sh 0

echo "== clean-old-files"
mkdir -p /var/tmp/lab-cleanup
touch -d '10 days ago' /var/tmp/lab-cleanup/old1 /var/tmp/lab-cleanup/old2
touch /var/tmp/lab-cleanup/new1
t "clean dry-run lists old files only" bash -c 'bash day22/clean-old-files.sh /var/tmp/lab-cleanup 7 | grep -q old1 && ! bash day22/clean-old-files.sh /var/tmp/lab-cleanup 7 | grep -q new1'
t "dry-run deleted nothing" test "$(ls /var/tmp/lab-cleanup | wc -l)" -eq 3
t "real delete" env DRY_RUN=0 bash day22/clean-old-files.sh /var/tmp/lab-cleanup 7
t "only the new file remains" test "$(ls /var/tmp/lab-cleanup)" = "new1"
nt "refuses /"            bash day22/clean-old-files.sh / 7
nt "refuses /etc"         bash day22/clean-old-files.sh /etc 7
nt "refuses /srv/data"    bash day22/clean-old-files.sh /srv/data 7
nt "refuses relative path" bash day22/clean-old-files.sh lab 7
nt "refuses missing args" bash day22/clean-old-files.sh
nt "refuses days=abc"     bash day22/clean-old-files.sh /var/tmp/lab-cleanup abc
nt "refuses /home via prefix" bash day22/clean-old-files.sh /var/tmp/../../home 7

echo "== offboard-user"
useradd -m -u 1500 -s /bin/bash alice
mkdir -p /home/alice/.ssh && echo "ssh-ed25519 AAAA test" > /home/alice/.ssh/authorized_keys
echo hello > /home/alice/file.txt
t "dry-run changes nothing" env DRY_RUN=1 bash day08/offboard-user.sh alice
t "account still has shell after dry-run" test "$(getent passwd alice | cut -d: -f7)" = "/bin/bash"
t "key still present after dry-run" test -f /home/alice/.ssh/authorized_keys
t "real offboard" env ARCHIVE_DIR=/tmp/arch bash day08/offboard-user.sh alice
t "shell is nologin" test "$(getent passwd alice | cut -d: -f7)" = "/usr/sbin/nologin"
t "authorized_keys parked" test -f /home/alice/.ssh/authorized_keys.disabled
t "account expired" bash -c 'chage -l alice | grep -i "account expires" | grep -vi never'
t "password locked" bash -c 'passwd -S alice | awk "{print \$2}" | grep -q L'
t "archive exists" bash -c 'ls /tmp/arch/alice-*.tar.gz'
nt "refuses root"   bash day08/offboard-user.sh root
nt "refuses unknown" bash day08/offboard-user.sh nosuchuser
nt "refuses no arg"  bash day08/offboard-user.sh

echo "== restic backup/restore"
export RESTIC_REPOSITORY=/var/tmp/restic-test
echo "lab-password-for-test" > /tmp/rpw; chmod 600 /tmp/rpw
export RESTIC_PASSWORD_FILE=/tmp/rpw
t "restic init" restic init
t "backup dry-run" env SRC=/tmp/sd DRY_RUN=1 bash day15/backup-data.sh
t "dry-run created no snapshot" bash -c '[ "$(restic snapshots --json | grep -c "\"id\"")" = "0" ]'
t "real backup" env SRC=/tmp/sd bash day15/backup-data.sh
t "snapshot exists" bash -c 'restic snapshots | grep -q lab'
t "restore-test identical" env SRC=/tmp/sd bash day16/restore-test.sh
echo "tamper" >> /tmp/sd/accounting/accounting-report-1.txt
nt "restore-test detects change" env SRC=/tmp/sd bash day16/restore-test.sh
rm -f /tmp/sd/accounting/accounting-report-2.txt
nt "restore-test detects missing file" env SRC=/tmp/sd bash day16/restore-test.sh
t "restic check" restic check
nt "backup refuses missing source" env SRC=/nonexistent bash day15/backup-data.sh
nt "backup refuses without env" env -u RESTIC_REPOSITORY bash day15/backup-data.sh

echo; echo "SUMMARY: pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
