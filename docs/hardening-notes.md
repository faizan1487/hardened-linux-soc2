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

## How the score moved

| Step | Lynis index | What changed |
|---|---|---|
| Fresh Ubuntu 24.04 + nginx | 59 | Baseline |
| `site.yml`, first version | 72 | SSH, ufw, fail2ban, auditd, updates, password/sudo policy, sysctl, permissions, LUKS, Wazuh |
| Second pass from the Lynis and Wazuh SCA findings | 83 | Blocked unused kernel modules, 6 more sysctls, SSH `MaxSessions 2` / `TCPKeepAlive no`, legal banner, process accounting, sysstat, debsums, apt-show-versions, libpam-tmpdir. Also security updates installed and a reboot. |

## Lynis suggestions still open after hardening (24)

| Lynis ID | Suggestion | Why it is open |
|---|---|---|
| PKGS-7388 (warning) | No security repository found | False positive. Lynis 3.0.9 does not read 24.04's deb822 `ubuntu.sources`. `noble-security` is configured and its updates are installed. |
| NETW-3200 ×4 | dccp / sctp / rds / tipc | **Already blocked**: `modprobe -n -v sctp` prints `install /bin/false`. Lynis only recognises the older `/bin/true` form. |
| SSH-7408 | Change the SSH port from 22 | Moving the port hides SSH from scanners but adds no real protection. Key-only auth and fail2ban are the control. |
| AUTH-9230 | Password hashing rounds | Lynis checks the `SHA_CRYPT_*` settings, but the system uses yescrypt (`ENCRYPT_METHOD YESCRYPT`), so those settings don't apply |
| DEB-0880 | Copy jail.conf to jail.local | The settings are in `/etc/fail2ban/jail.d/sshd.local`, which package updates never overwrite. That's the method the fail2ban docs recommend. |
| FINT-4350 | Install a file integrity tool | Covered by Wazuh FIM (realtime on `/etc`, `/usr/bin`, `/srv/data`). Lynis only looks for local tools like AIDE. |
| LOGG-2154 | Send logs to a remote host | Covered: the Wazuh agent ships auth, syslog, audit, fail2ban and nginx logs to the manager. Lynis looks only at rsyslog. |
| BOOT-5122 | GRUB password | See the table above |
| FILE-6310 ×3 | Separate `/home`, `/tmp`, `/var` | See the table above |
| HRDN-7230 | Malware scanner | See the table above |
| HTTP-6710 | HTTPS on nginx | See the table above |
| BOOT-5264 | Harden systemd services (`systemd-analyze security`) | Per-service sandboxing (`ProtectSystem=`, `NoNewPrivileges=`…) is a good next step. Not done here because it needs testing per service. |
| KRNL-6000 | Some sysctls differ from the Lynis profile | Left on purpose: `kernel.modules_disabled=1` would block all module loading until reboot; Ubuntu's `perf_event_paranoid=4` and `unprivileged_bpf_disabled=2` are already stricter than Lynis asks. |
| FILE-7524 | Restrict some file permissions | Lynis's own profile is stricter than CIS on a few files. The CIS-required files are set (`evidence/latest/file-permissions.txt`). |
| PKGS-7346 | Purge 1 removed package | Leftover config of `systemd-timesyncd`, which chrony replaced. Harmless. |
| AUTH-9284 | Review locked accounts | They are Ubuntu's system accounts (locked by design) |
| DEB-0810, NAME-4028, FIRE-4513, LYNIS | apt-listbugs, DNS domain, unused iptables rules, Lynis version | Informational, or Debian-only (apt-listbugs), with no security effect in this lab |
