# Capstone checklist: "Small office in a box"

Time budget: Day 29 about 3-4 hours (build and break), Day 30 about 2-3 hours (write-up and portfolio).
Work from a clean snapshot of all three VMs. Tick each line only when you ran the check command.

## A. Foundation (30 min)
- [ ] All three VMs boot; `ping 10.30.0.5` and `ping 10.30.0.10` work from client01.
- [ ] `nslookup srv-linux.corp.lab.test` and `nslookup dc01.corp.lab.test` answer from client01.
- [ ] Network diagram updated with real addresses (draw it by hand or with a diagram tool; photo is fine).

## B. People and access (45 min)
- [ ] 5 users from `users.csv` exist; each is in the right department group (`Get-ADGroupMember`).
- [ ] `\\dc01\Accounting`: accountant can write; a sales user gets "Access is denied" (the share name itself stays visible; access-based enumeration hides items INSIDE the share).
- [ ] One user signed in on client01 and received the screen-lock policy (`gpresult /r`).

## C. Service (30 min)
- [ ] Linux: `ansible-playbook site.yml` gives `changed=0` on the second run.
- [ ] `curl http://localhost` (srv-linux) returns the page; port 80 is allowed in ufw, SSH key login works, password login is off.

## D. Protection (45 min)
- [ ] restic backup of /srv/data finished; `restic snapshots` shows it; `restic check` passes.
- [ ] Restore test into a scratch directory matches the live data (`restore-test.sh`: identical).
- [ ] Copy of the repository exists OUTSIDE the VM (scp to your real computer).

## E. Watching (30 min)
- [ ] Zabbix shows srv-linux as available; the disk-space trigger and the trigger for the labweb service (port 8082) exist.

## F. The artificial failure (45 min)
- [ ] Take a snapshot called `capstone-before-failure`.
- [ ] Run exactly ONE failure from `inject-failure.sh` (disk, web or data).
- [ ] Record: time injected, time detected (by the monitoring, not by you), time fixed, how you knew.
- [ ] Fix it with the runbook you wrote on Day 26; undo with `inject-failure.sh undo` or restic restore.
- [ ] Write the post-mortem (template in day27) within 48 hours of "fixing" it.

## G. Portfolio folder (Day 30)
- [ ] Network diagram (PNG or PDF)
- [ ] `ansible/` project, `scripts/` (your edited versions), `runbooks/` (at least 2)
- [ ] One post-mortem, one drill log with restore time, one filled-in inventory
- [ ] README that says what the lab is, what is tested, what is NOT done, and how long it took
- [ ] No passwords, keys, tokens or real names in any file (search before publishing)
