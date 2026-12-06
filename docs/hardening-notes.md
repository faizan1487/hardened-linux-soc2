# Hardening notes: what was left unfixed, and why

Scores and the full reports are in `evidence/lynis/`.

## Left unfixed on purpose

| Item | Why it is left | What production would do |
|---|---|---|
| `ubuntu` user has passwordless sudo (`/etc/sudoers.d/90-cloud-init-users`) | Ansible needs to run without a prompt | A dedicated automation account with limited sudo, or sudo with a password through a PAM-backed vault |
| pam_faillock is configured (`/etc/security/faillock.conf`) but not switched on in the PAM stack | SSH is key-only, so PAM password lockout never applies. Editing `common-auth` by hand is easy to break. | Turn it on with a `pam-auth-update` profile once local passwords are in use |
| auditd rules are not immutable (`-e 2`) | Immutable rules need a reboot for every change, which breaks the idempotency workflow | Add `-e 2` as the last rule in production |
| No separate partitions for `/tmp`, `/var`, `/var/log`, `/home` (CIS 1.1.x) | Multipass cloud images have a single root disk | Partition at build time (Packer or autoinstall) |
| No GRUB password, no AppArmor profile review | A VM console isn't reachable from the network in the lab | Set a GRUB password and enforce AppArmor profiles for exposed services |
| No AIDE | Wazuh FIM covers the same need (file integrity) and sends alerts centrally | Keep Wazuh FIM, or add AIDE for an offline baseline |
| No malware scanner | Lynis suggests one, but it is too heavy for a 1 GB VM | ClamAV or an EDR agent |
| Plain HTTP on nginx | The demo page has no data and no domain for a certificate | TLS with Let's Encrypt, plus HSTS |
| Wazuh and attacker VMs are not hardened | Only `web1` is in scope as "the production server" | Apply `base_hardening` to every host |

## Lynis suggestions still open after hardening

_Filled in after the first run from `evidence/lynis/after-report.dat`._
