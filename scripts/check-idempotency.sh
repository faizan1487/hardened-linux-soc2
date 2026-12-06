#!/usr/bin/env bash
# Run site.yml twice. The second run must report changed=0 and failed=0 on every host.
# shellcheck source=lib/common.sh
source "$(dirname "$0")/lib/common.sh"
cd "$REPO_ROOT" || exit 1
export ANSIBLE_NOCOLOR=1 ANSIBLE_FORCE_COLOR=0

out="$REPO_ROOT/evidence/idempotency"
mkdir -p "$out"
stamp="$(date -u +%Y-%m-%d)"

log "Run 1 of site.yml"
ansible-playbook playbooks/site.yml > "$out/run1-$stamp.log" 2>&1 || { tail -40 "$out/run1-$stamp.log"; die "Run 1 failed"; }

log "Run 2 of site.yml (must change nothing)"
ansible-playbook playbooks/site.yml > "$out/run2-$stamp.log" 2>&1 || { tail -40 "$out/run2-$stamp.log"; die "Run 2 failed"; }

recap="$(sed -n '/PLAY RECAP/,$p' "$out/run2-$stamp.log")"
echo "$recap"
if grep -Eq 'changed=[1-9]|failed=[1-9]|unreachable=[1-9]' <<<"$recap"; then
  grep -B2 -E '^changed:' "$out/run2-$stamp.log" | head -40 || true
  die "Not idempotent: the second run changed something (see evidence/idempotency/run2-$stamp.log)"
fi
ok "Idempotent: second run reported changed=0 on every host"
