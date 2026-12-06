#!/usr/bin/env bash
# Delete the lab VMs and the generated inventory. Keeps evidence/, the vault and the SSH key.
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

require multipass

for vm in "${VMS[@]}"; do
  if vm_exists "$vm"; then
    log "Deleting $vm"
    multipass delete "$vm"
  fi
done
multipass purge
rm -f "$REPO_ROOT/inventory/hosts.ini" "$LAB_DIR/known_hosts" "$LAB_DIR/profile"
ok "Lab removed. evidence/ is kept."
