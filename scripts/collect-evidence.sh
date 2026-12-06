#!/usr/bin/env bash
# Collect dated SOC 2 evidence from the lab into evidence/<YYYY-MM-DD>/ and point evidence/latest at it.
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

day="$(date -u +%Y-%m-%d)"
dir="$REPO_ROOT/evidence/$day"
mkdir -p "$dir"
collected_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# capture FILE HOST COMMAND: run COMMAND as root on HOST and save it with a header saying how it was made.
capture() {
  local file="$1" host="$2" cmd="$3"
  {
    echo "# Collected: $collected_at"
    echo "# Host: $host"
    echo "# Command: $cmd"
    echo
    on "$host" "$cmd" 2>&1 || echo "(command exited non-zero)"
  } > "$dir/$file"
  echo "    $file"
}

log "Collecting evidence into evidence/$day/"

capture ssh-config.txt web1 \
  "sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication|authenticationmethods|allowgroups|maxauthtries|ciphers|macs|kexalgorithms|x11forwarding|allowtcpforwarding|loglevel|banner|clientaliveinterval)\b'; echo; echo '--- /etc/ssh/sshd_config.d/00-hardening.conf'; cat /etc/ssh/sshd_config.d/00-hardening.conf"

capture firewall-rules.txt web1 "ufw status verbose"

capture fail2ban-status.txt web1 "fail2ban-client status; echo; fail2ban-client status sshd; echo; cat /etc/fail2ban/jail.d/sshd.local"

capture auditd-rules.txt web1 "auditctl -s; echo; auditctl -l"

capture luks-status.txt web1 \
  "cryptsetup status srvdata; echo; cryptsetup luksDump /var/lib/luks/data.img | grep -Ev '^\s+(Salt|Digest):'; echo; findmnt /srv/data; echo; grep srvdata /etc/crypttab; echo; ls -l /etc/luks-keys/"

capture patch-status.txt web1 \
  "lsb_release -ds; uname -r; echo; echo '--- pending updates (simulated)'; apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null | grep -c '^Inst' || true; apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null | grep '^Inst' | grep -i security || echo 'no pending security updates'; echo; echo '--- unattended-upgrades'; systemctl is-enabled unattended-upgrades; cat /etc/apt/apt.conf.d/20auto-upgrades; echo; tail -n 20 /var/log/unattended-upgrades/unattended-upgrades.log 2>/dev/null || echo 'no unattended-upgrades log yet'; echo; test -f /var/run/reboot-required && echo 'REBOOT REQUIRED' || echo 'no reboot required'"

capture wazuh-agent-status.txt web1 \
  "systemctl is-active wazuh-agent; dpkg-query -W wazuh-agent; cat /var/ossec/var/run/wazuh-agentd.state; echo; grep -A6 '<syscheck>' /var/ossec/etc/ossec.conf; grep '<directories' /var/ossec/etc/ossec.conf"

{
  echo "# Collected: $collected_at"
  echo "# Host: wazuh (manager)"
  echo "# Command: /var/ossec/bin/agent_control -l"
  echo
  manager_exec "/var/ossec/bin/agent_control -l"
} > "$dir/wazuh-manager-agents.txt"
echo "    wazuh-manager-agents.txt"

capture sysctl.txt web1 "sysctl -a 2>/dev/null | grep -E '^(net.ipv4.(ip_forward|tcp_syncookies|conf.all.(rp_filter|accept_redirects|send_redirects|accept_source_route|log_martians))|kernel.(randomize_va_space|kptr_restrict|dmesg_restrict|yama.ptrace_scope)|fs.(suid_dumpable|protected_(hard|sym)links)) '"

capture file-permissions.txt web1 "stat -c '%A %U:%G %n' /etc/passwd /etc/shadow /etc/group /etc/gshadow /etc/ssh/sshd_config /etc/crontab /etc/cron.d /etc/sudoers.d/10-hardening /etc/luks-keys/data.key"

capture accounts-and-sudo.txt web1 "grep -E '^(PASS_MAX_DAYS|PASS_MIN_DAYS|PASS_WARN_AGE|UMASK|ENCRYPT_METHOD)' /etc/login.defs; echo; cat /etc/security/pwquality.conf.d/50-hardening.conf; echo; cat /etc/sudoers.d/10-hardening; echo; echo '--- members of sudo'; getent group sudo"

capture services.txt web1 "systemctl list-units --type=service --state=running --no-pager --no-legend; echo; echo '--- listening sockets'; ss -tlnpH"

log "Running a fresh Lynis scan for today's score"
on web1 "lynis audit system --quick --no-colors --cronjob >/dev/null 2>&1"
{
  echo "# Collected: $collected_at"
  echo "# Host: web1"
  echo "# Command: lynis audit system --quick; values from /var/log/lynis-report.dat"
  echo
  on web1 "grep -E '^(lynis_version|report_datetime_start|hardening_index)=' /var/log/lynis-report.dat"
  echo "warnings=$(on web1 "grep -c '^warning\[\]=' /var/log/lynis-report.dat" || true)"
  echo "suggestions=$(on web1 "grep -c '^suggestion\[\]=' /var/log/lynis-report.dat" || true)"
} > "$dir/lynis-score.txt"
echo "    lynis-score.txt"

log "Saving the latest Wazuh CIS benchmark (SCA) score"
alerts_since "1970-01-01" '.agent.name=="web1" and .data.sca.type=="summary"' | tail -n 1 \
  | jq '{collected: $at, policy: .data.sca.policy, score_percent: .data.sca.score, passed: .data.sca.passed,
         failed: .data.sca.failed, invalid: .data.sca.invalid, scanned_at: .timestamp}' --arg at "$collected_at" \
  > "$dir/wazuh-sca-score.json"
echo "    wazuh-sca-score.json ($(jq -r '.score_percent' "$dir/wazuh-sca-score.json")%)"

log "Exporting the last 24 hours of web1 alerts (level 5 and above)"
since="$(on wazuh "date -u -d '24 hours ago' +%Y-%m-%dT%H:%M:%S")"
alerts_since "$since" '.agent.name=="web1" and .rule.level >= 5' | jq -s '.' > "$dir/recent-alerts.json"
jq -r 'group_by(.rule.id) | map({id: .[0].rule.id, level: .[0].rule.level, count: length, description: .[-1].rule.description})
       | sort_by(-.level) | .[] | "\(.count)\tlevel \(.level)\trule \(.id)\t\(.description)"' \
  "$dir/recent-alerts.json" > "$dir/recent-alerts-summary.txt"
echo "    recent-alerts.json ($(jq length "$dir/recent-alerts.json") alerts), recent-alerts-summary.txt"

(cd "$dir" && shasum -a 256 ./*.txt ./*.json > SHA256SUMS)
ln -sfn "$day" "$REPO_ROOT/evidence/latest"
ok "Evidence saved in evidence/$day/ (evidence/latest points to it). Checksums in SHA256SUMS."
