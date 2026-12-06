# hardened-linux-soc2

**Lynis 59 → 83 · 3/3 attacks detected · idempotent (second run `changed=0`)**

Hardened Ubuntu servers, managed with Ansible, monitored with Wazuh, and mapped to SOC 2 controls, with evidence
for each one. The whole lab runs on a laptop with Multipass VMs and costs nothing.

## What it is, in simple words

A startup preparing for SOC 2 has to show an auditor two things about its servers:
1. They are locked down.
2. Someone notices when something bad happens.

This project does both on Ubuntu 24.04 and produces the proof:

- **Lock down.** Ansible roles apply a CIS-style baseline:
  - SSH with keys only
  - a firewall that denies by default
  - fail2ban
  - automatic security updates
  - auditd
  - an encrypted data disk
  - kernel and file-permission hardening
- **Notice.** A Wazuh agent watches files and logs and sends alerts to a Wazuh manager.
- **Prove.**
  - Lynis scores before and after hardening.
  - Three attack simulations, each with its saved alert.
  - A dated evidence folder.
  - A matrix that links each SOC 2 criterion to the code and the evidence.

**Who it's for:** engineers at a small company who run their own Linux servers and need to get ready for a SOC 2
audit, and anyone learning Linux hardening, Ansible or Wazuh.

## The lab

```mermaid
flowchart LR
  subgraph mac["Your Mac (Multipass)"]
    A["attacker<br/>512 MB<br/>attack scripts"]
    subgraph w1["web1 · 1 GB"]
      N["nginx demo page"]
      H["base_hardening<br/>ufw · fail2ban · auditd · sshd"]
      L["LUKS2 /srv/data"]
      AG["Wazuh agent<br/>FIM + logs"]
    end
    subgraph wz["wazuh · 1.5 GB (lite)"]
      M["Wazuh manager<br/>alerts.json"]
    end
    ANS["Ansible + make<br/>(on the Mac)"]
  end
  A -- "SSH brute force (port 22)" --> H
  AG -- "events, AES over 1514/tcp" --> M
  AG -. "enrollment with password, 1515/tcp" .-> M
  ANS -- "SSH (key only)" --> w1
  ANS -- SSH --> wz
  ANS -- "collect-evidence" --> E[("evidence/&lt;date&gt;/")]
```

## Quick start

You need macOS or Linux with [Multipass](https://multipass.run), plus `ansible`, `ansible-lint`, `yamllint`, `jq`
and `shellcheck`. You also need about 3 GB of free RAM and at least 8 GB of free disk.

```bash
brew install --cask multipass
brew install ansible ansible-lint yamllint jq shellcheck
ansible-galaxy collection install -r requirements.yml
make help
```

## 5-minute demo

```bash
make lab-up       # 3 VMs + inventory + random vault secrets            (~5 min the first time)
make harden       # Lynis "before" -> site.yml -> Lynis "after"         (~10 min)
make idempotency  # run site.yml twice, second run must be changed=0
make simulate     # brute force, file tamper, new sudo user -> alerts saved
make evidence     # dated evidence/<date>/ folder with SHA256SUMS
make lab-down     # delete the VMs when you're done
```

Then open:
- `evidence/latest/` for the dated evidence
- `evidence/simulations/` for the alerts
- `docs/soc2/controls-matrix.md` for how it all maps to SOC 2

## Before/after Lynis scores (web1)

<!-- LYNIS-SCORES -->
Measured on 2026-12-06 on the lite profile (Lynis 3.0.9, Wazuh 4.14.11, Ubuntu 24.04.5).

| Check | Before | After | Change |
|---|---|---|---|
| **Lynis hardening index** | **59** | **83** | +24 |
| Lynis warnings | 3 | 1 | −2 |
| Lynis suggestions | 47 | 24 | −23 |
| Wazuh SCA, CIS Ubuntu 24.04 v1.0.0 | 62% (first scan, after pass 1) | 63% (172 pass / 98 fail) | +1 |

**Sources:** `evidence/lynis/before-score.txt`, `evidence/lynis/after-score.txt`, `evidence/latest/wazuh-sca-score.json`.

**Why the two scores differ.**
- The Wazuh CIS score covers all of CIS (Levels 1 and 2, including items like separate partitions and the audit config), so it stays lower.
- Wazuh's first CIS scan only ran after hardening pass 1, when the agent was installed. So there is no true "before" CIS score.

**The one Lynis warning left (PKGS-7388)** is a false positive. Lynis 3.0.9 does not read Ubuntu 24.04's new
`ubuntu.sources` file format, so it misses the security repository. The security updates are installed.
<!-- /LYNIS-SCORES -->

What was left unfixed, and why: [docs/hardening-notes.md](docs/hardening-notes.md).

## Repository map

| Path | What it is |
|---|---|
| `scripts/lab-up.sh`, `scripts/lab-down.sh` | Create or delete the Multipass VMs. `lab-up` checks disk and RAM first and writes `inventory/hosts.ini`. |
| `roles/base_hardening` | CIS Ubuntu 24.04 Level 1 style hardening |
| `roles/encryption` | LUKS2 data volume at `/srv/data` |
| `roles/wazuh_manager`, `roles/wazuh_agent`, `roles/wazuh_repo` | Wazuh manager (lite: apt, full: Docker) and agent with FIM |
| `roles/webserver` | nginx demo page |
| `playbooks/` | `site.yml` (everything), `harden.yml`, `agents.yml`, `manager.yml`, `web.yml` |
| `scripts/simulate/` | The three attack simulations ([docs](docs/simulations.md)) |
| `scripts/collect-evidence.sh` | Builds `evidence/<date>/` |
| `docs/soc2/` | Controls matrix and three template policies |
| `docs/secrets.md` | How ansible-vault is used |

## Profiles

| Profile | Wazuh VM | Total RAM | Dashboard | Status |
|---|---|---|---|---|
| `lite` (default) | Wazuh manager from apt, 1.5 GB | ~3 GB | No: read alerts from `alerts.json` | Tested |
| `full` | Official wazuh-docker single-node stack (manager + indexer + dashboard), 4 GB | ~5.5 GB, so it needs a 16 GB machine | Yes | Built, **not run** |

Use `LAB_PROFILE=full make lab-up harden` on a 16 GB machine.

## Secrets

No secrets are in the repo. `make lab-up` creates a random vault password (`.vault-pass`) and an encrypted
`vault.yml`. Both are git-ignored. See [docs/secrets.md](docs/secrets.md).

## Limits (please read)

- **Not a SOC 2 report.** This shows technical controls on Linux servers and the evidence for them. It is **not**
  a SOC 2 certification, an audit or legal advice. SOC 2 also covers people, vendors, HR, risk assessment, change
  approval and more, and only an independent CPA firm can issue a SOC 2 report.
- **The demo ran on the lite profile.** That means the Wazuh manager only, with no indexer and no dashboard. Alerts
  were read from `/var/ossec/logs/alerts/alerts.json`.
  - The `full` profile adds the indexer and dashboard and needs **16 GB of RAM**. It is included, but it was not run
    here because the Mac used has 8 GB.
  - The full profile keeps wazuh-docker's default dashboard credentials. Change them before any use outside the lab.
  - The patched auditd decoder that names the changed file in alerts 100100–100107 is installed by the lite tasks
    only. On the full profile those alerts show the parent folder (for example `/etc/`) instead of the file.
- **Lite also means no CVE scan.** Wazuh vulnerability detection needs the indexer, so it is turned off in lite mode.
- **Patching was triggered once by hand.** The configured `unattended-upgrade` job was run once during the demo
  instead of waiting for its daily timer, and web1 was rebooted for the new kernel. `/srv/data` unlocked and mounted
  by itself after the reboot.
- **One target server.** Only `web1` is hardened. The Wazuh VM and the attacker VM are left at Ubuntu defaults.
- **The LUKS key file lives on the same server** so the volume opens at boot. This protects a copied disk image,
  not a running or stolen server. Production would use a TPM, Clevis/Tang or a cloud KMS.
- **Lab shortcuts:**
  - The `ubuntu` user has passwordless sudo for Ansible.
  - Alerts are stored, not sent to anyone.
  - There are no backups.
  - The demo page is plain HTTP.

  The gaps are listed in the [controls matrix](docs/soc2/controls-matrix.md#gaps-to-close-before-a-real-audit)
  and in [docs/hardening-notes.md](docs/hardening-notes.md).
- **The policies in `docs/soc2/policies/` are templates.** They match what the lab does, but a real company must
  change them and have them approved.
