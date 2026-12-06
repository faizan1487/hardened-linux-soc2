# Data Classification Policy

> **TEMPLATE.** This is a sample policy for the hardened-linux-soc2 lab. The storage rules match what the lab
> does. A real company must list its own data types and have it approved.

**Owner:** Head of Engineering · **Review:** every 12 months · **SOC 2:** CC6.1, CC6.7, C1.1

## 1. Purpose
Everyone knows how sensitive each piece of data is and how to store and send it.

## 2. Levels

| Level | Meaning | Examples in this lab | How it must be stored | How it may be sent |
|---|---|---|---|---|
| **Restricted** | Damage if anyone outside a named few sees it | LUKS key file, LUKS recovery passphrase, Wazuh enrollment password, SSH private keys, vault password | LUKS key: root-only file (`0400`) on the server. Other secrets: ansible-vault, or a git-ignored file outside the repo. Never in plain text in git. | Never by chat or email. Only Ansible over SSH. |
| **Confidential** | Customer or business data | Anything the app writes to `/srv/data` | Only in `/srv/data`, which is LUKS2-encrypted at rest and mounted `nodev,nosuid,noexec` with mode `0750` | Only over encrypted channels (SSH) |
| **Internal** | Useful to staff, low harm if leaked | Server logs, Wazuh alerts, evidence folders, this repo | On company systems. FIM never sends the contents of shadow, key or sudoers files into alerts. | Company channels |
| **Public** | Meant for anyone | The demo web page | Anywhere | Anywhere |

## 3. Rules
- If you are not sure of the level, treat the data as Confidential.
- Confidential data must not be written outside `/srv/data` on servers.
- Restricted data must not appear in logs, alerts, tickets or commits. ansible-lint and `.gitignore` help with this. Reviewers check it too.
- When a server is retired, close the LUKS volume and destroy its key file. Without the key, the data cannot be read.

## 4. Known gaps in the lab
- The LUKS key file sits on the same server as the volume, so the volume unlocks at boot without anyone typing a passphrase. This protects against a stolen disk image, not a stolen running server. In production, use a TPM, network-bound unlock (Clevis/Tang) or a cloud KMS.
