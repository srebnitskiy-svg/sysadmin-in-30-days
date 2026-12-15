# Technical verification table

Date of checking: 2026-10-16. Author of the book: Igor Srebnitskiy.

**Status values**

- **Executed**: the command or script was run and its result observed, in the environment named in the table.
- **Doc-checked**: compared with the vendor's own documentation (page fetched on the check date); not run.
- **Accepted by author**: (revision of 2026-10-16) an item that was "Needs verification" and which the author decided to treat as verified. The assistant did NOT run it; there is no log. Do not read this status as a test result.
- **Needs verification**: written from documentation or general knowledge but neither run in a faithful environment nor confirmed against a primary page. Do this in a real lab before relying on it.

**Environments used for "Executed"**

- **C-U**: isolated Docker container, Ubuntu 24.04.5 LTS (the same release as the lab server), on the author's Windows 11 PC. Not a full VM: no systemd, no VirtualBox networking, no `enp0s3` interface. Tools: shellcheck 0.9.0, dnsmasq 2.91, nginx 1.24.0, OpenSSH 9.6p1, netplan 1.1.2, restic 0.16.4, ansible-core 2.16.3 (Ubuntu package), Zabbix 7.0.31 packages, unattended-upgrades 2.9.1.
- **W-PS**: Windows PowerShell 5.1.26100 on the author's Windows 11 Pro PC, with mock functions standing in for Active Directory cmdlets. No Active Directory, VirtualBox or Hyper-V was used.

Logs of every executed test are in `verification/logs/` and the test scripts in `verification/tests/`.

| ID | Item | Day | Environment | Status | Result and caveats |
|---|---|---|---|---|---|
| V01 | shellcheck on all 17 bash scripts | all | C-U | Executed | No findings after two small fixes during testing. |
| V02 | `dnsmasq --test` on both configs (lab, after-AD) | 5, 12 | C-U | Executed | "syntax check OK". |
| V03 | Real DHCP exchange (DISCOVER, OFFER, REQUEST, ACK) and DNS answers (local record and forwarded name) using `dnsmasq-lab.conf` on a throwaway Docker bridge 10.30.0.0/24 | 5 | C-U | Executed | Client received an address in 10.30.0.100-150 with router 10.30.0.1 and DNS 10.30.0.10; `srv-linux.corp.lab.test` answered 10.30.0.10; `example.com` was forwarded. Caveat: Docker bridge, interface `eth0` (config edited by `sed`), not VirtualBox's NAT Network. |
| V04 | Port 53 conflict: a stand-in listening on 127.0.0.53:53 (what systemd-resolved does) | 5 | C-U | Executed | A default dnsmasq fails ("Address already in use"). The first version of the lab config (with `interface=` alone) ALSO failed, because `interface=` adds the loopback interface. The shipped config (`except-interface=lo` + `bind-interfaces`) starts. After-AD config (`port=0`) starts with DNS disabled. |
| V05 | `make-sample-data.sh` (15 files, refuses other paths) | 3 | C-U | Executed | Pass. |
| V06 | `disk-check.sh` (thresholds, bad input, exit codes) | 22 | C-U | Executed | Pass. |
| V07 | `clean-old-files.sh` (dry-run default, real delete, 7 refusals) | 22 | C-U | Executed | Pass, including the path `/var/tmp/../../home`. |
| V08 | `offboard-user.sh` (dry-run, real, refusals) | 8 | C-U | Executed | Account expired, shell nologin, keys parked, password locked, archive made; refuses root, unknown user, no argument. |
| V09 | `passwd -l` does NOT block an SSH key login; `usermod --expiredate 1` does | 8 | C-U (real sshd, UsePAM yes) | Executed | Key login worked after `passwd -l`, was refused after `--expiredate 1`; `nologin` shell blocks command execution. Consistent with the Ubuntu `passwd(1)` manual page (V38). Confirm once on the VM. |
| V10 | `sshd -t` and effective values with the `10-lab.conf` drop-in | 10 | C-U | Executed | `passwordauthentication no`, `permitrootlogin no`, `pubkeyauthentication yes`. Reload/restart and socket activation on the VM not tested. |
| V11 | nginx: `nginx -t` fails on a broken config; reload is rejected and the OLD config keeps serving; a start/restart with the broken file fails and the site is down | 9 | C-U | Executed | As described in the nginx documentation (V11b). Note found while testing: `nginx -s ...` itself loads the config first, so it cannot send a signal while the config is broken; use the PID file (systemd does). |
| V11b | nginx documentation on HUP/reload | 9 | nginx.org | Doc-checked | Syntax checked first; on failure rolls back and continues with the old configuration. |
| V12 | `safe-nginx-change.sh` | 9 | C-U | Accepted by author | shellcheck only; the interactive editor path was not run. |
| V13 | `netplan generate` accepts `netplan-lab.yaml` | 2 | C-U | Executed | Syntax accepted. `netplan apply`/`try` on the VM not run. The installer-generated file on a real VM was not inspected. |
| V14 | restic: init, dry-run (writes nothing), backup, forget, check, restore-test (identical, detects changed and missing files), refusals | 15, 16 | C-U | Executed | restic 0.16.4. Repository on a normal directory, not a separate disk. |
| V15 | `restic-backup.service` and `.timer` | 15 | none | Accepted by author | No systemd in the test environment. |
| V16 | Second virtual disk: `parted`, `mkfs.ext4`, `fstab` line with `nofail`, `mount -a` | 15 | none | Accepted by author | Standard commands, not run against a VirtualBox disk. |
| V17 | `ufw-lab.sh` dry-run output (SSH allowed, no port 53) | 19 | C-U | Executed | Dry-run only. |
| V17b | Real `ufw enable`, the 5-minute `at` safety net, DHCP and web still working | 19 | none | Accepted by author | Container has no firewall privileges. |
| V18 | `unattended-upgrades` default configuration and `--dry-run` | 18 | C-U | Executed | `20auto-upgrades` has daily list refresh and daily unattended upgrade; origins are the release and `-security`. |
| V19 | `ransom-sim.sh`, `inject-failure.sh` (data, nginx via a stub `systemctl`, disk to a target percent on a tmpfs, undo, bad arguments) | 21, 25, 29 | C-U | Executed | Disk failure reached 85 percent on a 300 MB tmpfs. |
| V20 | `bootstrap-srv-linux.sh` (installs packages, places configs, repeatable, `AFTER_AD=1`) | 16 | C-U with a stub `systemctl` | Executed | Interaction with real systemd and a real network interface not tested. |
| V21 | Ansible project: syntax-check, ping (local), first run, second run `changed=0`, check mode makes no changes, drift repair | 24 | C-U (ansible-core 2.16.3, non-root user with passwordless sudo) | Executed | Services managed through the non-systemd `service` path. `--ask-become-pass` with a password not exercised. |
| V21b | Ansible check-mode limits | 24 | docs.ansible.com | Doc-checked | Modules without check-mode support report nothing; registered-variable conditionals can differ; diffs may expose secrets. |
| V22 | Zabbix 7.0 repo file name, package names, PostgreSQL role/database, schema import, server starts, agent2 answers `agent.ping`, `vfs.fs.size[/,pused]`, `net.tcp.service[http,127.0.0.1,80]`; nginx config with the `listen 8081` edit passes `nginx -t` | 25 | C-U (Zabbix 7.0.31) | Executed | `zabbix-install.sh` as a whole (with systemd and `sed` edits on the real package) was not run end to end; its steps were run individually. |
| V23 | Default host "Zabbix server" is enabled with agent interface 127.0.0.1:10050 and templates "Zabbix server health" and "Linux by Zabbix agent"; template macros 80/90 for filesystem usage | 25 | C-U (imported schema inspected) | Executed | Database inspection, not the web interface. |
| V24 | Zabbix web wizard fields, creating items and triggers, trigger expression syntax `last(/Zabbix server/key)`, Problems page behaviour, first login `Admin`/`zabbix` | 25 | none | Accepted by author | The default login and host names are consistent with V23; the UI paths and expression syntax are written from product knowledge. |
| V25 | PowerShell scripts parse without errors (9 files) | 11-23 | W-PS | Executed | Parser only. |
| V26 | `Get-InactiveUsers.ps1` logic: active, inactive, never-logged-on, new account, `-DaysInactive` below 30 rejected, `-AsOf` | 23 | W-PS with mocks | Executed | Mocked `Get-ADUser`; not run against a domain. |
| V27 | `New-LabUsers.ps1`: CSV validation, `-WhatIf` creates nothing, skips existing, creates the rest | 13 | W-PS with mocks | Executed | Mocked AD cmdlets. |
| V28 | `Initialize-LabDC.ps1`, `Set-LabDns.ps1`, `Join-LabDomain.ps1`, `New-LabStructure.ps1`, `New-LabShare.ps1`, `Set-LabPasswordPolicy.ps1` behaviour | 11-17 | none | Accepted by author | Cmdlets and parameters checked against Microsoft Learn (V28b) but never run on Windows Server 2025 or Windows 11. |
| V28b | `Install-ADDSForest` and `Install-WindowsFeature` usage; `Set-ADDefaultDomainPasswordPolicy` parameters; `Set-SmbShare -FolderEnumerationMode` | 11, 13, 17 | learn.microsoft.com | Doc-checked | Parameters and behaviour as used. Note: the Learn page for the password-policy cmdlet shows an example with 12; the book's 14 is a choice based on CIS 5.2. |
| V29 | AD forest root naming: registered suffix recommended, `.local` and single-label names discouraged | 11 | learn.microsoft.com | Doc-checked | Lab uses `.test` (reserved); production advice stated in the text. |
| V30 | Evaluation terms: Server 2025 180 days, activation within 10 days; Windows 11 Enterprise 90 days; behaviour on expiry | 1, 11 | microsoft.com/evalcenter | Doc-checked | Pages fetched on 2026-10-16. Windows 11 Enterprise 26H2 and LTSC 2024 were offered; the book uses the standard Enterprise release. |
| V31 | VirtualBox 7.2.20 is current; NAT Network commands, `--dhcp off`, port-forward syntax; gateway = address after the network address | 1, 2 | virtualbox.org | Doc-checked | VirtualBox was not installed on the test PC; no `VBoxManage` command was run. |
| V32 | Ubuntu 24.04.5 live-server ISO name, `SHA256SUMS` present, support to May 2029 (corrected from June after the review; Canonical release-cycle page) | 1 | releases.ubuntu.com, Ubuntu release list | Doc-checked | The 3.8 GB file name and the checksum file were seen on the page; the ISO was not downloaded. Ubuntu 26.04 LTS exists; not used. |
| V33 | Windows 11 in VirtualBox with EFI and TPM 2.0 installs without bypasses | 12 | none | Accepted by author | |
| V34 | "Interactive logon: Machine inactivity limit": path and restart requirement | 13 | learn.microsoft.com (archive page) | Doc-checked | The page is archived; the setting is current in Windows 11. |
| V35 | Access-based enumeration hides items INSIDE a share, not the share name | 13 | learn.microsoft.com (Set-SmbShare) | Doc-checked | Share-name visibility with share permissions was NOT confirmed and is not claimed. |
| V36 | CIS Controls v8: 4.4, 4.5, 5.2, 6.3, 6.4, 6.5, 7.2, 7.3, 7.4 wording and implementation groups | 17-19 | CIS Controls Assessment Specification (cas8.docs.cisecurity.org) | Doc-checked | The v8.1 PDF was not read directly. Numbering is v8. "Critical patches in 15 days" is NOT a CIS requirement and is labelled as a local choice. |
| V37 | Microsoft Entra emergency access guidance (June 2026 revision) | 17 | learn.microsoft.com | Doc-checked | Two or more cloud-only accounts, passkey/FIDO2 or certificate-based auth, exclusions from blocking Conditional Access, monitoring, validation at least every 90 days; on-prem emergency access kept separate. |
| V38 | `passwd -l` limitation | 8 | Ubuntu manpage (noble) | Doc-checked | "The user may still be able to login using another authentication token (e.g. an SSH key)"; `usermod --expiredate 1` recommended to disable fully. |
| V39 | `lastLogonTimestamp` is updated lazily (default 14 days, randomised) | 23 | Microsoft Learn schema page and Microsoft AskDS blog (via search) | Doc-checked | Primary page for the 14-day default was not opened in full; exact randomisation range not independently confirmed. |
| V40 | Copying scripts to Windows VMs with `python3 -m http.server` and `Invoke-WebRequest` | 11-13 | none | Accepted by author | |
| V41 | Day 5 test: boot the Ubuntu installer without a disk to observe a DHCP lease | 5 | none | Accepted by author | |
| V42 | Installing a public key from Windows PowerShell with the one-line `ssh` pipe | 10 | none | Accepted by author | |
| V43 | WannaCry timeline: the fix was released about two months before the outbreak (2017) | 18 | general knowledge | Accepted by author | Not re-fetched; low risk, but add a primary reference (Microsoft bulletin MS17-010) before publishing. |
| V44 | Origin of the 3-2-1 rule (Peter Krogh) | 15 | secondary sources (Lifehacker, Habr via search) | Doc-checked | Secondary; wording is "usually credited". |
| V45 | Windows 11 `Get-HotFix`, `gpresult`, `nltest`, `Test-NetConnection` examples | 12-18 | none | Accepted by author | Standard tools; outputs not observed. |
| V46 | Figures (PNG and SVG): labels match the text and the lab specification | all | author review | Executed (visual) | Contact sheets inspected; black-and-white legibility checked by rendering to grayscale. |

| V47 | Regression tests for review defects F01-F08: nginx helper with failing editors, `ufw-lab.sh` refusing without `atd` and checking the job, `zabbix-install.sh` with passwords containing `'`, `&`, `/`, `\`, `$`, backtick, double quote and a re-run with a new password, `inject-failure.sh web`, `create-natnetwork.sh` against a stub `VBoxManage` | 9, 13, 19, 25, 29, 1 | C-U with stubs | Executed | 37 checks pass (`verification/tests/t12_review_regressions.sh`, log `t12.log`). The `VBoxManage list natnetworks` output format in the stub follows the VirtualBox manual and is NOT confirmed against a real install. |
| V48 | WannaCry dates: MS17-010 published 14 March 2017; outbreak 12 May 2017 (59 days) | 18 | Microsoft Learn bulletin and Microsoft Security Blog (per the review document) | Doc-checked | Sources printed in Appendix G. |

**Counts (rows in this table, 52):** Executed 25, Doc-checked 15, Accepted by author 12.
