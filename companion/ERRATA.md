# Errata and corrections: System Administrator in 30 Days

Author: Igor Srebnitskiy. List as of the revised English edition, October 2026. This file is the official list until an online page exists; the same table is in Appendix F of the book.

## How to report a problem

Send the author a short message with:

1. the day and step ("Day 12, step 6");
2. the exact command or action;
3. what you expected;
4. what happened (copy the output; remove passwords);
5. your versions: host operating system, VirtualBox, the ISO file names and build numbers;
6. what you tried next, if anything.

The author reproduces the problem if possible, corrects the text or the companion file, adds a line to the log below with the date, and credits the reader if they wish.

## Known open items (not errors found, but not yet confirmed in a real lab)

See `UNVERIFIED_ITEMS.md` in the project folder and `verification/verification-table.md`. Items that need VirtualBox, a real Windows Server 2025 or Windows 11 machine, real systemd or the Zabbix web interface were accepted by the author without a recorded test run.

## Corrections made before publication

| ID | Where | Problem | Correction |
|---|---|---|---|
| E01 | Day 5 | dnsmasq failed to start beside systemd-resolved when `interface=` was used alone | Added `except-interface=lo` and `bind-interfaces`; tested against a stand-in for the conflict |
| E02 | Day 8 | `passwd -l` described as blocking an account | Explained that SSH keys keep working; added `usermod --expiredate 1`, key removal and a test |
| E03 | Day 9 | Story contradicted nginx behaviour | Rewritten: a rejected reload keeps the old configuration; a restart with a broken file fails |
| E04 | Day 9 | The nginx helper did not restore the file when the editor failed | Editor failures, failed tests and failed reloads now restore the backup |
| E05 | Day 13 | Access-based enumeration implied hiding the share name | Text limited to items inside the share |
| E06 | Day 16 | Rebuilding the VM omitted creating the mount point and the host-key step | Added `mkdir -p /mnt/backup`, `mountpoint` checks, the new SSH host key, and a list of settings to redo |
| E07 | Day 17 | Emergency access advice given as one rule | Split into Microsoft Entra and on-premises guidance |
| E08 | Day 18 | WannaCry timeline unsourced; Ubuntu support date given as June 2029 | Dates and primary sources added (14 March and 12 May 2017); support date corrected to May 2029 |
| E09 | Day 15 | Historical attribution of the 3-2-1 rule not supported by a primary source | Attribution removed |
| E10 | Day 19 | The safety-net job was cancelled with a command that cannot see root's jobs; the script did not check that `atd` was running | Instructions changed to `sudo atq`; the script now stops unless `atd` runs and the job exists |
| E11 | Day 22 | `set -u` described as protection against empty values; `DRY_RUN` declared but unused | Explicit checks added; dry-run implemented and tested |
| E12 | Day 23 | The inactive-user report could be mistaken for an action list | Report only; limits of `lastLogonTimestamp` explained; `-AsOf` added |
| E13 | Day 25 | Stopping nginx also removed the Zabbix web interface and made the alert invisible | A separate `labweb` service on port 8082 is now the monitored target |
| E14 | Day 25 | The installer broke on passwords containing `'`, `&`, `/` or `\`, and a re-run did not update the password | Password passed as a psql variable and written with `printf`; re-run synchronises; tested |
| E15 | Day 13 | The share script could leave other explicit permissions in place and ignored `icacls` failures | Saves the old ACL, uses SIDs, checks every exit code, stops on unexpected entries |
| E16 | Day 1 | Network script accepted an existing network without checking it | Checks range, DHCP and port forwards; stops on a wrong range |
| E17 | Days 11-12 | Execution policy, shell mix-up (`%USERDOMAIN%` in PowerShell) and the Windows 11 local-account promise | Clarified; the Microsoft account caveat stated |

## Log after publication

(none yet)
