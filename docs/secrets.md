# Secrets and ansible-vault

The repository contains **no secrets**. The two secrets the lab needs live in an encrypted vault file that is
not committed.

| Secret | Used by | Where it lives |
|---|---|---|
| Wazuh enrollment password | Manager and agent (`/var/ossec/etc/authd.pass`) | `vault_wazuh_enrollment_password` |
| LUKS recovery passphrase | Second key slot of the `/srv/data` volume | `vault_luks_recovery_passphrase` |

## How it works
1. `make lab-up` calls `scripts/vault-init.sh`. If they don't exist yet, it creates:
   - `.vault-pass`: a random vault password (git-ignored, mode 0600);
   - `inventory/group_vars/all/vault.yml`: random values for the secrets above, encrypted with `ansible-vault` (also git-ignored).
2. The scripts behind `make` export `ANSIBLE_VAULT_PASSWORD_FILE=.vault-pass` (in `scripts/lib/common.sh`), so playbooks decrypt the vault automatically.
3. `inventory/group_vars/all/main.yml` maps the vault values to readable names. Tasks that use them have `no_log: true`, so they never appear in Ansible output.

## Common commands
```bash
export ANSIBLE_VAULT_PASSWORD_FILE=.vault-pass
ansible-vault view inventory/group_vars/all/vault.yml     # read the secrets
ansible-vault edit inventory/group_vars/all/vault.yml     # change a secret, then: make harden
ansible-vault rekey inventory/group_vars/all/vault.yml    # change the vault password
```

## Other key material
- **Lab SSH key** (`.lab/id_ed25519`): made by `lab-up`, git-ignored, used only to reach the lab VMs.
- **LUKS key file** (`/etc/luks-keys/data.key` on web1): 512 random bytes, made on the server and never copied off it. It is root-only, mode 0400. See the limits in `docs/soc2/policies/data-classification.md`.

## Opening the volume with the recovery passphrase
If the key file is lost:
```bash
ansible-vault view inventory/group_vars/all/vault.yml   # copy vault_luks_recovery_passphrase
multipass shell web1
sudo cryptsetup open /var/lib/luks/data.img srvdata     # paste the passphrase
sudo mount /dev/mapper/srvdata /srv/data
```

## Team use
For a team, keep the vault password in a password manager and have `.vault-pass` be a small script that reads it
(Ansible runs the file if it is executable). Commit the encrypted `vault.yml` only once everyone shares the same vault password.
