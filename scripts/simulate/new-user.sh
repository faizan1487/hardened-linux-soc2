#!/usr/bin/env bash
# Add a user with sudo rights on web1. Expect Wazuh 5902 (new user, from auth.log) and
# 100100 (auditd identity key: /etc/passwd, /etc/shadow, /etc/group changed).
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

user="soc2-intruder"
since="$(manager_now)"

log "Creating sudo user '$user' on web1"
on web1 "id $user >/dev/null 2>&1 && userdel -r $user 2>/dev/null; useradd -m -s /bin/bash -G sudo $user"

log "Waiting for the Wazuh alerts"
wait_for_alert "$since" '.agent.name=="web1" and .rule.id=="5902"' 120 >/dev/null \
  || die "No 'new user added' alert (5902)"
wait_for_alert "$since" '.agent.name=="web1" and .rule.id=="100100"' 60 >/dev/null \
  || die "No auditd identity alert (100100)"
filter='.agent.name=="web1" and (.rule.id | IN("5901","5902","5904","100100"))'
save_alerts new-user "$since" "$filter"

log "Removing '$user'"
on web1 "userdel -r $user 2>/dev/null || true"
ok "new-user: done"
