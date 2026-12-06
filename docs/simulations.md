# Attack simulations

Run all three with `make simulate`, or one at a time with `scripts/simulate/<name>.sh`. Each script does four things:
1. Triggers the attack.
2. Waits for the matching alert in the manager's `alerts.json`.
3. Saves the alert JSON to `evidence/simulations/`.
4. Cleans up, so it can run again.

**Seeing alerts in the lite profile.** There is no dashboard, so read alerts with:
```bash
multipass exec wazuh -- sudo tail -f /var/ossec/logs/alerts/alerts.json | jq '{time: .timestamp, rule: .rule.id, level: .rule.level, desc: .rule.description}'
```
**Seeing alerts in the full profile.** Open `https://<wazuh VM IP>` and log in to the dashboard. The menu paths below are for Wazuh 4.14.

## 1. SSH brute force (`ssh-bruteforce.sh`)

**What it does.** From `attacker`, it tries 20 SSH logins as made-up users (`admin1`…`admin20`) against `web1`.

**Expected result**
- **fail2ban** bans the attacker's IP after 5 failures. ufw then rejects its SSH traffic.
- **Wazuh rule 5710**, level 5: "sshd: Attempt to login using a non-existent user", once per attempt.
- **Wazuh rule 5712**, level 10: "sshd: brute force trying to get access to the system". Fires when 8 or more attempts get through within 2 minutes.
- **Wazuh rule 100120**, level 10, custom: "fail2ban banned <ip> (jail: sshd)".

**Where to look in the dashboard**
- *Threat intelligence → Threat Hunting → Events*, filter `rule.id: (5710 or 5712 or 100120)`.
- *Security operations → TSC*, under CC6.6 and CC7.4.

**Evidence:** `evidence/simulations/ssh-bruteforce-alerts.json`, `evidence/simulations/ssh-bruteforce-fail2ban.txt`

**SOC 2:** CC6.6, CC7.2, CC7.4

## 2. File tamper (`file-tamper.sh`)

**What it does.** Waits for the agent's first FIM scan, appends a line to `/etc/hosts` on `web1`, then removes it.

**Expected result**
- **Wazuh rule 550**, level 7: "Integrity checksum changed". `syscheck.path` is `/etc/hosts`, and `syscheck.diff` shows the added line, because `/etc` has `report_changes` on.
- **Wazuh rule 100106**, level 5, custom: auditd key `system_locale`, for the write to `/etc/hosts`.

**Where to look in the dashboard**
- *Endpoint security → File Integrity Monitoring → Events*, agent `web1`, file `/etc/hosts`.

**Evidence:** `evidence/simulations/file-tamper-alerts.json`

**SOC 2:** CC6.8, CC7.1, CC8.1

## 3. New sudo user (`new-user.sh`)

**What it does.** Runs `useradd -G sudo soc2-intruder` on `web1`, then deletes the user.

**Expected result**
- **Wazuh rule 5902**, level 8: "New user added to the system", from auth.log.
- **Wazuh rule 5901**: "New group added to the system", for the user's own group.
- **Wazuh rule 100100**, level 10, custom: "auditd: account database changed (/etc/passwd …)". This comes from the auditd `identity` key.

**Where to look in the dashboard**
- *Threat intelligence → Threat Hunting → Events*, filter `rule.id: (5901 or 5902 or 100100)`.
- *Security operations → TSC*, under CC6.2 and CC6.3.

**Evidence:** `evidence/simulations/new-user-alerts.json`

**SOC 2:** CC6.2, CC6.3, CC7.2
