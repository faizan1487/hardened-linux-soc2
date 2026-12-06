#!/usr/bin/env bash
# Install the web server, take a "before" Lynis scan, run site.yml, take an "after" scan.
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$REPO_ROOT" || exit 1

[[ -f inventory/hosts.ini ]] || die "No inventory. Run: make lab-up"

if on web1 "test -f /etc/ssh/sshd_config.d/00-hardening.conf"; then
  warn "web1 is already hardened; keeping the existing 'before' Lynis scan"
else
  log "Installing nginx so the 'before' scan sees the same services as 'after'"
  ansible-playbook playbooks/web.yml
  "$REPO_ROOT/scripts/lynis-scan.sh" before
fi

log "Running site.yml (manager, web, hardening, encryption, agent)"
ansible-playbook playbooks/site.yml

"$REPO_ROOT/scripts/lynis-scan.sh" after
