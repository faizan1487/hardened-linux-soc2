# Access Control Policy

> **TEMPLATE.** This is a sample policy for the hardened-linux-soc2 lab. It describes what the lab really
> enforces. A real company must change it to fit its own people, systems and risk, and have it approved.

**Owner:** Head of Engineering · **Review:** every 12 months · **SOC 2:** CC6.1, CC6.2, CC6.3, CC6.6

## 1. Purpose
Only the right people get into our Linux servers, with only the rights they need, and we can prove it.

## 2. Scope
All Linux servers managed by this repository (in the lab, `web1`).

## 3. Rules

**Logging in**
- Server access is by SSH with a personal public key. Passwords, keyboard-interactive login and root login are turned off. *(sshd drop-in `00-hardening.conf`)*
- Only members of the `sudo` group can log in over SSH. *(`AllowGroups sudo`)*
- After 5 failed SSH logins from one address in 10 minutes, the address is blocked for 1 hour. *(fail2ban)*

**Network**
- Inbound traffic is denied by default. Only SSH (22) and HTTP (80) are open on web servers. *(ufw)*

**Admin rights**
- Admin rights come only from the `sudo` group. Every sudo command is logged, with its input and output. *(`/etc/sudoers.d/10-hardening`)*
- sudo access times out after 5 minutes.
- Only root may schedule jobs with cron or at.

**Accounts**
- Accounts and group membership are changed only through Ansible in git. Any other change raises a Wazuh alert, which is investigated as in the Incident Response policy. *(auditd key `identity`, Wazuh rules 5902 and 100100)*
- If local passwords are used, they must be at least 14 characters long and use 4 character classes, and they expire after 365 days. *(pwquality, login.defs)*
- Leavers lose access the same working day: their key is removed and their account is deleted through Ansible.

**Secrets**
- Secrets are never stored in git in plain text. They are kept in ansible-vault, and the vault password is kept outside the repository. *(`docs/secrets.md`)*

## 4. Reviews
Every quarter the owner lists sudo group members (`evidence/latest/accounts-and-sudo.txt`), confirms each one is still needed, and records the review.

## 5. Known exceptions in the lab
- The `ubuntu` user has passwordless sudo, so that Ansible can run without a prompt. In production, use a dedicated automation account with sudo limited to what it needs.
