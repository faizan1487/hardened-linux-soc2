#!/usr/bin/env bash
# Create the vault password file and an encrypted vault with random secrets, if missing.
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

require ansible-vault openssl

VAULT_PASS="$REPO_ROOT/.vault-pass"
VAULT_FILE="$REPO_ROOT/inventory/group_vars/all/vault.yml"

if [[ ! -f "$VAULT_PASS" ]]; then
  log "Creating .vault-pass (git-ignored)"
  umask 077
  openssl rand -base64 32 > "$VAULT_PASS"
fi

if [[ ! -f "$VAULT_FILE" ]]; then
  log "Creating encrypted inventory/group_vars/all/vault.yml with random secrets"
  umask 077
  cat > "$VAULT_FILE" <<VAULT
---
vault_wazuh_enrollment_password: "$(openssl rand -hex 24)"
vault_luks_recovery_passphrase: "$(openssl rand -base64 33 | tr -d '/+=' | cut -c1-40)"
VAULT
  ansible-vault encrypt --vault-password-file "$VAULT_PASS" "$VAULT_FILE" >/dev/null
fi
ok "Vault ready. View it with: ansible-vault view inventory/group_vars/all/vault.yml"
