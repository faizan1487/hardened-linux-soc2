#!/usr/bin/env bash
# Change /etc/hosts on web1 and expect a Wazuh FIM alert (rule 550, integrity checksum changed).
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

log "Waiting for the agent's first FIM scan to finish"
for _ in $(seq 1 60); do
  on web1 "grep -q 'File integrity monitoring scan ended' /var/ossec/logs/ossec.log" && break
  sleep 5
done

since="$(manager_now)"
marker="# soc2-tamper-test $(date -u +%s)"
log "Appending a line to /etc/hosts on web1"
on web1 "echo '$marker' >> /etc/hosts"

log "Waiting for the FIM alert"
filter='.agent.name=="web1" and .syscheck.path=="/etc/hosts" and (.rule.id=="550" or .rule.id=="100106")'
wait_for_alert "$since" '.agent.name=="web1" and .rule.id=="550" and .syscheck.path=="/etc/hosts"' 120 >/dev/null \
  || die "No FIM alert (550) for /etc/hosts"
save_alerts file-tamper "$since" "$filter"

log "Restoring /etc/hosts"
on web1 "sed -i '/^# soc2-tamper-test /d' /etc/hosts"
ok "file-tamper: done"
