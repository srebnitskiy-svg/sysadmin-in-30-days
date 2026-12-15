# Companion files: System Administrator in 30 Days

These files belong to the book by Igor Srebnitskiy. The book text tells you WHY and WHAT; these files give you the
exact, tested text you would otherwise have to type.

**Rule zero:** run everything here only in the isolated lab (see `lab/LAB-SPEC.md`). Never run these scripts on
a machine that holds anything you care about.

## Folder map

| Folder | Day | Contents |
|---|---|---|
| `lab/` | 1 | `LAB-SPEC.md` (versions, VM sizes, addresses, snapshots), `create-natnetwork.sh` / `.ps1` |
| `day02/` | 2 | `netplan-lab.yaml` |
| `day03/` | 3 | `make-sample-data.sh` |
| `day05/` | 5, 12 | `dnsmasq-lab.conf`, `dnsmasq-after-ad.conf` |
| `day06/` | 6 | `fault.sh`, `heal.sh` |
| `day08/` | 8 | `offboard-user.sh` |
| `day09/` | 9 | `lab-site.conf`, `index.html`, `safe-nginx-change.sh` |
| `day10/` | 10 | `10-lab.conf` (sshd drop-in) |
| `day11/` | 11 | `Initialize-LabDC.ps1`, `Set-LabDns.ps1` |
| `day12/` | 12 | `Join-LabDomain.ps1` |
| `day13/` | 13 | `users.csv`, `New-LabStructure.ps1`, `New-LabUsers.ps1`, `New-LabShare.ps1` |
| `day15/` | 15 | `restic-env.sh`, `backup-data.sh`, `restic-backup.service`, `restic-backup.timer` |
| `day16/` | 16 | `restore-test.sh` |
| `day17/` | 17 | `Set-LabPasswordPolicy.ps1` |
| `day18/` | 18 | `inventory-template.csv` |
| `day19/` | 19 | `ufw-lab.sh` |
| `day22/` | 22 | `disk-check.sh`, `clean-old-files.sh` |
| `day23/` | 23 | `Get-InactiveUsers.ps1` |
| `day24/ansible/` | 24 | `ansible.cfg`, `inventory.ini`, `site.yml`, `templates/` |
| `day25/` | 25 | `zabbix-install.sh`, `labweb.service` |
| `day26/` | 26 | `runbook-template.md`, `ticket-template.md` |
| `day27/` | 27 | `postmortem-template.md` |
| `day29/` | 29-30 | `inject-failure.sh`, `capstone-checklist.md`, `capstone-report-template.md` |
| `rebuild/` | 16, any | `bootstrap-srv-linux.sh` |

## How to get the files into the lab

From your host computer (SSH is forwarded to port 2222, set up on Day 1-2):

```
scp -P 2222 -r companion youradmin@127.0.0.1:~/
```

Then on srv-linux: `cd ~/companion`. Scripts ending in `.sh` need the execute bit once:
`chmod +x day*/*.sh rebuild/*.sh lab/*.sh`. PowerShell scripts are copied to the Windows VMs by drag-and-drop
(VirtualBox shared clipboard is not required) or by `scp`/`Copy-Item` over the network.

## Conventions

* Every script that changes something has a dry-run or a `-WhatIf` switch, and the book tells you to use it first.
* Every script that could delete data refuses obviously dangerous targets.
* Placeholders you must replace are written in capitals, for example `USERNAME`.
* No script contains a real password. Lab passwords are typed by you and recorded in your lab passport.

## What was tested, and what was not

See `../verification/verification-table.md`. In short: the Linux/bash/Ansible/dnsmasq/nginx/restic/SSH/Zabbix
back-end items were executed in isolated Ubuntu 24.04 containers; PowerShell syntax and the pure logic of two
scripts were executed with mocks; everything that needs a real Windows Server, Windows 11 client, VirtualBox
or the Zabbix web interface is marked "needs lab verification" there.

## Reporting a problem

The list of corrections is `ERRATA.md` in this folder (also reproduced in Appendix F of the book). How to report a problem: see Appendix F.
