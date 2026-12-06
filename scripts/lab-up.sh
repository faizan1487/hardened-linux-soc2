#!/usr/bin/env bash
# Create the lab VMs with Multipass and write the Ansible inventory.
# Usage: LAB_PROFILE=lite|full scripts/lab-up.sh
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

require multipass jq ssh-keygen ansible-vault

case "$LAB_PROFILE" in
  lite)
    WAZUH_MEM=1536M; WAZUH_DISK=8G;  WAZUH_CPUS=2; NEED_MEM_MB=2000 ;;
  full)
    WAZUH_MEM=4G;    WAZUH_DISK=30G; WAZUH_CPUS=2; NEED_MEM_MB=6000 ;;
  *) die "LAB_PROFILE must be 'lite' or 'full', got '$LAB_PROFILE'" ;;
esac

log "Checking the Mac has room (profile: $LAB_PROFILE)"
disk="$(free_disk_gb)"
mem="$(free_mem_mb)"
echo "    free disk: ${disk} GB (need at least ${MIN_FREE_DISK_GB} GB)"
echo "    available memory: ${mem} MB (need about ${NEED_MEM_MB} MB)"
(( disk >= MIN_FREE_DISK_GB )) || die "Only ${disk} GB of disk free. Free up space and try again."
if (( mem < NEED_MEM_MB )); then
  [[ "${FORCE:-0}" == "1" ]] || die "Not enough free memory. Close other apps, or run with FORCE=1 to try anyway."
  warn "Low memory, continuing because FORCE=1"
fi

mkdir -p "$LAB_DIR"
echo "$LAB_PROFILE" > "$LAB_DIR/profile"

if [[ ! -f "$LAB_DIR/id_ed25519" ]]; then
  log "Creating a lab-only SSH key in .lab/ (git-ignored)"
  ssh-keygen -q -t ed25519 -N "" -C "hardened-linux-soc2-lab" -f "$LAB_DIR/id_ed25519"
fi

cat > "$LAB_DIR/cloud-init.yaml" <<CLOUD
#cloud-config
ssh_authorized_keys:
  - $(cat "$LAB_DIR/id_ed25519.pub")
timezone: Etc/UTC
CLOUD

launch() {
  local name="$1" cpus="$2" mem="$3" disk="$4"
  if vm_exists "$name"; then
    ok "$name already exists"
    multipass start "$name" >/dev/null 2>&1 || true
    return
  fi
  log "Launching $name (${cpus} CPU, ${mem} RAM, ${disk} disk)"
  multipass launch 24.04 --name "$name" --cpus "$cpus" --memory "$mem" --disk "$disk" \
    --cloud-init "$LAB_DIR/cloud-init.yaml" --timeout 900
}

launch wazuh    "$WAZUH_CPUS" "$WAZUH_MEM" "$WAZUH_DISK"
launch web1     1 1G   6G
launch attacker 1 512M 4G

"$REPO_ROOT/scripts/gen-inventory.sh"
"$REPO_ROOT/scripts/vault-init.sh"
export ANSIBLE_VAULT_PASSWORD_FILE="$REPO_ROOT/.vault-pass"

log "Waiting for SSH on all hosts"
cd "$REPO_ROOT" || exit 1
for _ in $(seq 1 30); do
  if ansible all -m ansible.builtin.ping -o >/dev/null 2>&1; then
    ansible all -m ansible.builtin.ping -o
    ok "Lab is up. Next: make harden"
    exit 0
  fi
  sleep 5
done
die "Hosts did not answer over SSH. Check: multipass list"
