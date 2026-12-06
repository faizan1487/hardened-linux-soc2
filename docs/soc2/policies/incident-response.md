# Incident Response Policy

> **TEMPLATE.** This is a sample policy for the hardened-linux-soc2 lab. It describes what the lab really
> detects and does. A real company must add real names, contacts and legal duties, and have it approved.

**Owner:** Security Lead · **Review:** every 12 months, and after every incident · **SOC 2:** CC7.2, CC7.3, CC7.4, CC7.5

## 1. Purpose
Spot security events quickly, decide whether they are incidents, contain them, and learn from them.

## 2. Detection
Wazuh collects these from every server: auth logs, syslog, auditd, fail2ban, nginx logs and file integrity monitoring (FIM) on `/etc`, `/usr/bin` and `/srv/data`. Alerts are stored on the Wazuh manager. In the lite profile they are in `/var/ossec/logs/alerts/alerts.json`.

## 3. Severity and response time

| Wazuh level | Severity | Examples in this lab | Triage within |
|---|---|---|---|
| 12+ | Critical | Multiple high alerts at once, rootkit found | 1 hour |
| 10–11 | High | fail2ban ban (100120), SSH brute force (5712), account files changed (100100), sudoers changed (100101) | 4 hours |
| 7–9 | Medium | FIM change in `/etc` or `/usr/bin` (550), SSH config changed (100103), kernel module loaded (100105) | 1 business day |
| 3–6 | Low | Failed login (5710), sudo used (100102) | Weekly review |

## 4. Steps
1. **Triage.** Read the alert. Check whether a planned change explains it, and look for the commit in git. If it is explained, close it with a note.
2. **Declare.** If not explained, open an incident record with the time, host, alert IDs and the person handling it.
3. **Contain.** Block the source (fail2ban does this automatically for SSH brute force), disable the account, or isolate the host.
4. **Eradicate and recover.** Re-run `make harden` to put the server back to its known config, rotate any affected keys or secrets, and confirm `make idempotency` passes.
5. **Communicate.** Tell the owner and, where the law or a contract requires it, the affected customers.
6. **Learn.** Within 5 business days, write what happened, why, and what will change. Add a detection rule if one was missing.

## 5. Evidence to keep
The alert JSON, commands run, timeline and lessons learned, kept for at least 12 months. The simulations in `scripts/simulate/` are practice runs of steps 1–4; their output is in `evidence/simulations/`.

## 6. Known gaps in the lab
- Nobody is paged. Alerts are stored, not sent. In production, send level 10+ alerts to an on-call channel.
