#!/usr/bin/env bash
# From the attacker VM, try many SSH logins with made-up user names against web1.
# Expected: fail2ban bans the attacker, and Wazuh raises 5710 (each attempt), 5712 (brute force,
# when 8+ attempts get through) and 100120 (fail2ban ban, custom rule).
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

WEB1_IP="$(vm_ip web1)"
ATTACKER_IP="$(vm_ip attacker)"
since="$(manager_now)"

log "SSH brute force: attacker ($ATTACKER_IP) -> web1 ($WEB1_IP), 20 attempts"
multipass exec attacker -- bash -c "
  for i in \$(seq 1 20); do
    timeout 6 ssh -o BatchMode=yes -o PubkeyAuthentication=no -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null -o ConnectTimeout=4 -o LogLevel=ERROR \
      \"admin\$i@$WEB1_IP\" true >/dev/null 2>&1
    printf '.'
    sleep 0.3
  done; echo" || true

log "Checking that fail2ban banned the attacker"
sleep 3
on web1 "fail2ban-client status sshd" | tee "$SIM_OUT/ssh-bruteforce-fail2ban.txt"
grep -q "$ATTACKER_IP" "$SIM_OUT/ssh-bruteforce-fail2ban.txt" || die "fail2ban did not ban $ATTACKER_IP"
ok "fail2ban banned $ATTACKER_IP"

log "Confirming the attacker can no longer reach SSH"
if multipass exec attacker -- timeout 5 bash -c "echo > /dev/tcp/$WEB1_IP/22" 2>/dev/null; then
  warn "Port 22 still answers from the attacker"
else
  ok "Port 22 is blocked for the attacker"
fi

log "Waiting for the Wazuh alerts"
filter='.agent.name=="web1" and (.rule.id=="5710" or .rule.id=="5712" or .rule.id=="100120")'
wait_for_alert "$since" '.agent.name=="web1" and .rule.id=="100120"' 120 >/dev/null \
  || die "No fail2ban ban alert (100120) from Wazuh"
save_alerts ssh-bruteforce "$since" "$filter"

log "Unbanning the attacker so the simulation can run again"
on web1 "fail2ban-client set sshd unbanip $ATTACKER_IP" >/dev/null
ok "ssh-bruteforce: done"
