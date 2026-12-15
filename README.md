<h1 align="center">SYSTEM ADMINISTRATOR in 30 Days</h1>

<p align="center">
  <b>Companion files for the book</b><br>
  <i>Real IT Skills. A Little Humor. Backups That Work.</i>
</p>

<p align="center">
  <img alt="Ubuntu Server 24.04" src="https://img.shields.io/badge/Ubuntu_Server-24.04_LTS-E95420?logo=ubuntu&logoColor=white">
  <img alt="Windows Server 2025" src="https://img.shields.io/badge/Windows_Server-2025-0078D4">
  <img alt="VirtualBox 7.2" src="https://img.shields.io/badge/VirtualBox-7.2-183A61">
  <img alt="Bash and PowerShell" src="https://img.shields.io/badge/scripts-Bash_%7C_PowerShell-4EAA25">
</p>

<p align="center">
  <a href="https://www.amazon.com/dp/B0HN94RKWR"><b>Get the book on Amazon</b></a>
</p>

---

The book takes you from "I can turn a computer on" to running a small office network in thirty days,
in a home lab of three virtual machines. The book explains **why** and **what**. This repository holds
the exact scripts, configuration files and templates, so you can spend your time on the work
instead of retyping it.

> [!WARNING]
> **Rule zero.** Run everything here only in the isolated lab described in
> [`companion/lab/LAB-SPEC.md`](companion/lab/LAB-SPEC.md). Never run these scripts on a machine
> that holds anything you care about.

## Quick start

1. Download this repository: **Code > Download ZIP**, or
   ```bash
   git clone https://github.com/srebnitskiy-svg/sysadmin-in-30-days.git
   ```
2. Keep `companion/` and `verification/` together, next to your lab folder.
3. Open the book at Day 1 and follow it. Each day tells you which file to use and when.

## The lab at a glance

| Machine | Role | OS |
|---|---|---|
| `srv-linux` | Web, DHCP, DNS, backups, monitoring | Ubuntu Server 24.04 LTS |
| `dc01` | Domain controller, Group Policy, file share | Windows Server 2025 (evaluation) |
| `client01` | Office workstation joined to the domain | Windows 11 Enterprise (evaluation) |

All three sit on one VirtualBox NAT Network, `labnet` (10.30.0.0/24), hidden from your home network.
Host needs: 4 cores with virtualization, 16 GB RAM, 150 GB free SSD. Full details are in
[`LAB-SPEC.md`](companion/lab/LAB-SPEC.md).

## Thirty days, file by file

| Week | Days | Topics | Files |
|---|---|---|---|
| **1. Foundations** | 1-7 | Lab plan, Linux server, command line, networking, DHCP and DNS, troubleshooting | [`lab/`](companion/lab) [`day02`](companion/day02) [`day03`](companion/day03) [`day05`](companion/day05) [`day06`](companion/day06) |
| **2. Servers and people** | 8-14 | Users and offboarding, services and logs, nginx, SSH keys, Active Directory, Group Policy, file share | [`day08`](companion/day08) [`day09`](companion/day09) [`day10`](companion/day10) [`day11`](companion/day11) [`day12`](companion/day12) [`day13`](companion/day13) |
| **3. Don't lose it** | 15-21 | Backups with restic, restore drill, passwords and MFA, patching, firewall, phishing, incident response | [`day15`](companion/day15) [`day16`](companion/day16) [`day17`](companion/day17) [`day18`](companion/day18) [`day19`](companion/day19) [`day20`](companion/day20) [`day21`](companion/day21) |
| **4. Work smarter** | 22-30 | Bash, PowerShell, Ansible, Zabbix monitoring, tickets and runbooks, post-mortems, capstone | [`day22`](companion/day22) [`day23`](companion/day23) [`day24`](companion/day24) [`day25`](companion/day25) [`day26`](companion/day26) [`day27`](companion/day27) [`day29`](companion/day29) |

Lost a server mid-book? [`companion/rebuild/bootstrap-srv-linux.sh`](companion/rebuild) brings the Linux
server back to a known state (Days 14 and 16 show how).

## Repository layout

```
companion/        files for each day of the book
  README.md       folder map, conventions, how to copy files into the lab
  ERRATA.md       known corrections and open items
  lab/            lab specification and network setup scripts
  day02 ... day29 scripts, configs and templates, by day
  rebuild/        rebuild the Linux server from scratch
verification/     how the files were tested
  verification-table.md   52 checks: what was run, where, and the limits
  tests/          the test scripts
  logs/           their output
```

## Safe by design

- Every script that changes something has a dry-run mode or a `-WhatIf` switch, and the book has you use it first.
- Every script that could delete data refuses obviously dangerous targets.
- No file contains a real password. You type lab passwords yourself.

## How it was tested

The Bash scripts, dnsmasq, nginx, SSH, restic, Ansible and Zabbix back-end steps were run in isolated
Ubuntu 24.04 containers. PowerShell was checked for syntax and run with mocks. Steps that need a real
VirtualBox, Windows Server or Windows 11 machine are marked as not yet confirmed in a real lab.
See [`verification/verification-table.md`](verification/verification-table.md) for each check.

## Found a problem?

[Open an issue](../../issues/new/choose) with the day and step, the exact command, what you expected,
what happened and your versions. Check [`ERRATA.md`](companion/ERRATA.md) first: it may already be listed.
Remove passwords and personal data before posting.

## About the book

**SYSTEM ADMINISTRATOR in 30 Days** is a hands-on course for beginners: no IT job, certificates
or Linux experience needed. It is available on Amazon in Kindle and paperback:
**[amazon.com/dp/B0HN94RKWR](https://www.amazon.com/dp/B0HN94RKWR)**
