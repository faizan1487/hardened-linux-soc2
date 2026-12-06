#!/usr/bin/env bash
# Run a Lynis audit on web1 and save the report and hardening index under evidence/lynis/.
# Usage: scripts/lynis-scan.sh before|after
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"

label="${1:?usage: lynis-scan.sh before|after}"
out="$REPO_ROOT/evidence/lynis"
mkdir -p "$out"

log "Running Lynis on web1 ($label)"
on web1 "command -v lynis >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq lynis >/dev/null"
on web1 "lynis audit system --quick --no-colors --cronjob >/dev/null 2>&1"

on web1 "cat /var/log/lynis-report.dat" > "$out/$label-report.dat"
on web1 "cat /var/log/lynis.log" > "$out/$label-lynis.log"

score="$(awk -F= '/^hardening_index=/ {print $2}' "$out/$label-report.dat")"
warnings="$(grep -c '^warning\[\]=' "$out/$label-report.dat" || true)"
suggestions="$(grep -c '^suggestion\[\]=' "$out/$label-report.dat" || true)"
version="$(awk -F= '/^lynis_version=/ {print $2}' "$out/$label-report.dat")"
cat > "$out/$label-score.txt" <<SCORE
scan: $label
date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)
host: web1
lynis_version: $version
hardening_index: $score
warnings: $warnings
suggestions: $suggestions
SCORE
ok "Lynis $label: hardening index $score ($warnings warnings, $suggestions suggestions)"
