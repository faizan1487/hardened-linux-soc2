#!/usr/bin/env bash
# Shared helpers for the lab scripts. Source this file; don't run it.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LAB_DIR="$REPO_ROOT/.lab"
LAB_PROFILE="${LAB_PROFILE:-$(cat "$LAB_DIR/profile" 2>/dev/null || echo lite)}"
# shellcheck disable=SC2034  # used by the scripts that source this file
VMS=(wazuh web1 attacker)
# shellcheck disable=SC2034
MIN_FREE_DISK_GB=8

# Playbooks decrypt the vault with this file once vault-init has created it.
if [[ -f "$REPO_ROOT/.vault-pass" ]]; then
  export ANSIBLE_VAULT_PASSWORD_FILE="$REPO_ROOT/.vault-pass"
fi

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m OK\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mFAIL\033[0m %s\n' "$*" >&2; exit 1; }

require() {
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is not installed"
  done
}

vm_ip() {
  multipass info "$1" --format json | jq -r --arg n "$1" '.info[$n].ipv4[0] // empty'
}

vm_exists() {
  multipass info "$1" >/dev/null 2>&1
}

# IP of a lab host, from the generated inventory (falls back to asking Multipass).
host_ip() {
  local ip
  ip="$(awk -v h="$1" '$1 == h { for (i = 2; i <= NF; i++) if ($i ~ /^ansible_host=/) { sub(/^ansible_host=/, "", $i); print $i } }' \
    "$REPO_ROOT/inventory/hosts.ini" 2>/dev/null)"
  [[ -n "$ip" ]] || ip="$(vm_ip "$1")"
  echo "$ip"
}

# Run a command as root on a VM over SSH with the lab key. (multipass exec hangs intermittently.)
on() {
  local vm="$1"; shift
  ssh -n -i "$LAB_DIR/id_ed25519" -o BatchMode=yes -o ConnectTimeout=10 -o ServerAliveInterval=15 \
    -o UserKnownHostsFile="$LAB_DIR/known_hosts" -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR \
    "ubuntu@$(host_ip "$vm")" "sudo bash -c $(printf '%q' "$*")"
}

# Run a command inside the Wazuh manager, wherever it lives for this profile.
manager_exec() {
  if [[ "$LAB_PROFILE" == "full" ]]; then
    on wazuh "docker exec single-node-wazuh.manager-1 $*"
  else
    on wazuh "$*"
  fi
}

# Current UTC time on the manager, in the same format as alert timestamps.
manager_now() {
  on wazuh "date -u +%Y-%m-%dT%H:%M:%S"
}

# Print alerts from alerts.json newer than $1 that match the jq filter $2.
# Lines are parsed one by one so a half-written last line is skipped.
alerts_since() {
  local since="$1" filter="$2"
  manager_exec "cat /var/ossec/logs/alerts/alerts.json" \
    | jq -cR --arg since "$since" "fromjson? | select(.timestamp >= \$since) | select($filter)"
}

# Wait up to $3 seconds for at least one alert matching $2 newer than $1.
wait_for_alert() {
  local since="$1" filter="$2" timeout="${3:-180}" waited=0 out
  while (( waited < timeout )); do
    out="$(alerts_since "$since" "$filter" || true)"
    if [[ -n "$out" ]]; then
      printf '%s\n' "$out"
      return 0
    fi
    sleep 5
    waited=$((waited + 5))
  done
  return 1
}

free_disk_gb() {
  df -g "$HOME" | awk 'NR==2 {print $4}'
}

# Memory macOS could give to new VMs, in MB, from memory_pressure's "free percentage"
# (it counts purgeable and file-backed pages, which vm_stat's free count leaves out).
free_mem_mb() {
  local pct total
  pct="$(memory_pressure | awk -F': ' '/free percentage/ {gsub(/%/,"",$2); print $2}')"
  total="$(sysctl -n hw.memsize)"
  echo $(( total * pct / 100 / 1048576 ))
}
