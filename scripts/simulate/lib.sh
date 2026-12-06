#!/usr/bin/env bash
# Helpers for the attack simulations. Source this file.
# shellcheck source=../lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

SIM_OUT="$REPO_ROOT/evidence/simulations"
mkdir -p "$SIM_OUT"

# save_alerts NAME SINCE FILTER: write matching alerts as a JSON array to evidence/simulations/NAME-alerts.json
save_alerts() {
  local name="$1" since="$2" filter="$3" file="$SIM_OUT/$1-alerts.json"
  alerts_since "$since" "$filter" | jq -s '.' > "$file"
  local count
  count="$(jq length "$file")"
  echo "    saved $count alert(s) to evidence/simulations/$name-alerts.json"
  jq -r '.[] | "    rule \(.rule.id) level \(.rule.level): \(.rule.description)"' "$file" | sort | uniq -c
}
