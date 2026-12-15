# Lab specification (single route used by the whole book)

Checked against vendor pages on 2026-10-16. Vendors change download pages and version numbers; if something
differs, trust the vendor page and note the difference in your journal.

## 1. Software (one choice each)

| Role | Product and version used in the book | Where to get it | Notes |
|---|---|---|---|
| Hypervisor | Oracle VirtualBox 7.2.20 (latest on the download page on 2026-10-16) | virtualbox.org/wiki/Downloads | x86-64 hosts (Windows, Linux, Intel Mac). Apple Silicon Macs cannot run these x86 guests. |
| Linux server | Ubuntu Server 24.04.5 LTS (standard support to May 2029) | ubuntu.com/download/server | Verify the SHA256 checksum (Day 1). Ubuntu 26.04 LTS also exists; the book uses 24.04 because the Zabbix 7.0 packages in Day 25 were tested on it. |
| Windows server | Windows Server 2025, Standard, Desktop Experience, evaluation ISO | microsoft.com/evalcenter (registration required) | Evaluation lasts 180 days; it must be activated over the internet within 10 days or it shuts down. |
| Windows client | Windows 11 Enterprise evaluation ISO (26H2 at the time of checking) | microsoft.com/evalcenter (Microsoft account required) | Evaluation lasts 90 days; an expired evaluation shuts the PC down every hour. Home edition cannot join a domain. |
| Backup tool | restic (Ubuntu package, 0.16.x on 24.04) | `apt install restic` | |
| Monitoring tool | Zabbix 7.0 LTS (7.0.31 tested) with PostgreSQL and nginx | repo.zabbix.com | |

Alternatives, one line each (not used anywhere else in the book): Proxmox VE or Hyper-V instead of VirtualBox;
Debian instead of Ubuntu; Rocky Linux if you want the Red Hat family; borg instead of restic; Prometheus + Grafana
instead of Zabbix.

## 2. Host computer

| Item | Minimum | Comfortable |
|---|---|---|
| CPU | 4 cores / 8 threads with hardware virtualization enabled in firmware | 6+ cores |
| RAM | 16 GB (run only the VMs the day needs, see section 5) | 32 GB |
| Free disk | 150 GB on an SSD | 250 GB |
| Internet | needed for installers and updates | |

Windows hosts: if Hyper-V, WSL2 or "Memory integrity" are enabled, VirtualBox still works but is slower. That is
normal. Do not change security settings of your main PC just for the lab; accept the slowness.

## 3. Virtual machines

| VM name | OS | vCPU | RAM | Disk | Extra |
|---|---|---|---|---|---|
| srv-linux | Ubuntu Server 24.04 | 2 | 3 GB | 25 GB | second disk 10 GB (`backup.vdi`, added on Day 15) |
| dc01 | Windows Server 2025 | 2 | 4 GB | 60 GB | |
| client01 | Windows 11 Enterprise | 2 | 4 GB | 64 GB | EFI and TPM 2.0 enabled in VM settings (VirtualBox 7 offers both) |

Zabbix server (Day 25) runs on srv-linux. The Zabbix documentation lists 8 GiB RAM for a "small installation"
of about 1,000 metrics; the lab monitors a handful of items, so 3 GB is used here. If the web UI is sluggish,
give srv-linux 4 GB.

## 4. Network (the part beginners usually get wrong)

* ONE VirtualBox NAT Network named `labnet`, range 10.30.0.0/24, VirtualBox's own DHCP server OFF.
* Every VM has ONE network adapter, "Attached to: NAT Network", name `labnet`.
* The NAT Network gives the VMs internet access and keeps them hidden from your home network. Nothing in the lab is
  bridged, so no lab machine can receive an address from your home router and your home router never sees a lab DHCP
  server.
* Why not a second adapter: a domain controller with two adapters (one internal, one NAT) registers both addresses
  in DNS and breaks Active Directory name resolution in confusing ways. One adapter avoids the problem.
* Why not 192.168.56.0/24: that is VirtualBox's default host-only range; 10.30.0.0/24 avoids a clash.
* Port forwards (host 127.0.0.1 only): 2222 -> srv-linux:22 (SSH), 8080 -> srv-linux:80 (web), 8081 -> srv-linux:8081 (Zabbix UI). The small `labweb` service on srv-linux (port 8082, bound to 127.0.0.1) is only a monitoring target for Days 25 and 29; it is not forwarded.
* The VirtualBox manual says the NAT Network gateway is the address after the network's base address
  (10.30.0.1 here) and that this may change in the future. Day 2 contains a check (`ping 1.1.1.1`) that tells you at once
  if it is wrong on your VirtualBox version.

| Machine | Address | Mask | Gateway | DNS (what it uses) |
|---|---|---|---|---|
| NAT gateway | 10.30.0.1 | /24 | - | - |
| dc01 | 10.30.0.5 (static) | /24 | 10.30.0.1 | itself (127.0.0.1) after Day 11 |
| srv-linux | 10.30.0.10 (static) | /24 | 10.30.0.1 | 1.1.1.1, 9.9.9.9 |
| client01 | 10.30.0.100-150 (DHCP from srv-linux) | /24 | 10.30.0.1 | 10.30.0.10 until Day 12, then 10.30.0.5 |

Domain: `corp.lab.test`, NetBIOS name `CORP`. (Microsoft recommends a subdomain of a registered domain in production
and advises against unregistered suffixes such as .local. `.test` is reserved for testing and is never delegated.)

## 5. Which machines run on which days

| Days | srv-linux | dc01 | client01 |
|---|---|---|---|
| 1-10 | on | off (not built yet) | off |
| 11 | on | on | off |
| 12-14 | on | on | on |
| 15-16 | on | off | off |
| 17 | on | on | off |
| 18-19 | on | on | on (patching and firewall checks) |
| 20-21 | on | off | off |
| 22, 24, 25 | on | off | off |
| 23 | off | on | off |
| 29 | on | on | on |

## 6. Snapshots (names to use) and how to get back

| When | VM | Snapshot name |
|---|---|---|
| After Ubuntu install and static IP works (Day 2) | srv-linux | `d02-clean` |
| After DHCP/DNS works (Day 5) | srv-linux | `d05-dhcp-dns` |
| Before any hardening (Day 10) | srv-linux | `d10-before-ssh-hardening` |
| After AD promotion and DNS (Day 11) | dc01 | `d11-dc-ready` |
| After domain join (Day 12) | client01 | `d12-joined` |
| After users/groups/share (Day 13) | dc01 | `d13-structure` |
| Before the restore drill (Day 16) | srv-linux | `d16-before-drill` |
| Before the nginx exercise (Day 9) | srv-linux | `d09-before-nginx` |
| Before the restore drill (Day 16) | srv-linux | `d16-before-drill` (listed above) |
| Before patching (Day 18) | dc01, client01 | `d18-before-updates` |
| Before the firewall (Day 19) | srv-linux | `d19-before-firewall` |
| Before the tabletop drill (Day 21) | srv-linux | `d21-before-drill` |
| Optional start of Day 22 | srv-linux | `d22-start` |
| Before Ansible (Day 24) | srv-linux | `d24-before-ansible` |
| Before Zabbix (Day 25), and after it works | srv-linux | `d25-before-zabbix`, `d25-zabbix-ready` |
| Before the capstone failure (Day 29) | all | `capstone-before-failure` |

* Restore a snapshot: VirtualBox Manager -> the VM -> Snapshots -> select -> Restore.
* A snapshot is not a backup. It lives on the same disk, grows over time and a deleted VM takes its snapshots with it.
* Total rebuild of srv-linux: see `rebuild/bootstrap-srv-linux.sh` (about 30 minutes plus the restore).
* Rebuild of dc01 or client01: reinstall from the ISO and rerun the Day 11-13 scripts (about 60 minutes each).
  A fresh install from the ISO starts a new evaluation period; restoring a snapshot does not.

## 7. Evaluation limits you must plan around

* Windows Server 2025 evaluation: 180 days, activation within 10 days (internet needed). Convertible to a retail
  edition (not covered here).
* Windows 11 Enterprise evaluation: 90 days. After expiry the desktop turns black and the PC shuts down every hour.
* Do not put real personal data into the evaluation machines. Do not use them for work.
* If you finish the book after the evaluation period ended, rebuild the Windows VMs from fresh ISOs.
