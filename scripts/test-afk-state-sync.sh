#!/usr/bin/env bash
# test-afk-state-sync.sh — unit checks for afk-state-sync
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# shellcheck source=scripts/lib/afk-state-sync.sh
source "$ROOT/scripts/lib/afk-state-sync.sh"

fail=0
echo "=== test-afk-state-sync ==="

plan="$(_afk_sync_plan_action "done " "MERGED")"
[[ "$plan" == *"noop:done-ok"* ]] && echo "  OK: done+MERGED noop" || { echo "  FAIL: done+MERGED ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "done " "OPEN")"
[[ "$plan" == *"repair:remove-done,add-in-progress"* ]] && echo "  OK: done+OPEN premature repair" || { echo "  FAIL: done+OPEN ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "done " "CLOSED")"
[[ "$plan" == *"reopen:"* ]] && echo "  OK: done+CLOSED reopen" || { echo "  FAIL: done+CLOSED ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "in-progress " "NONE")"
[[ "$plan" == *"recover:"* ]] && echo "  OK: in-progress stuck recover" || { echo "  FAIL: stuck ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "in-progress " "OPEN")"
[[ "$plan" == *"noop:awaiting-merge"* ]] && echo "  OK: in-progress+OPEN awaiting merge" || { echo "  FAIL: in-progress OPEN ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "in-progress " "MERGED")"
[[ "$plan" == *"repair:add-done,remove-in-progress"* ]] && echo "  OK: in-progress+MERGED → done" || { echo "  FAIL: in-progress MERGED ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "pr-open " "OPEN")"
[[ "$plan" == *"repair:add-in-progress,remove-pr-open"* ]] && echo "  OK: pr-open OPEN → in-progress" || { echo "  FAIL: pr-open OPEN ($plan)" >&2; fail=1; }

plan="$(_afk_sync_plan_action "pr-open " "MERGED")"
[[ "$plan" == *"repair:add-done,remove-pr-open"* ]] && echo "  OK: pr-open MERGED → done" || { echo "  FAIL: pr-open MERGED ($plan)" >&2; fail=1; }

export AFK_SYNC_LABEL_FIXTURE="$TMP/labels.fixture"
export AFK_SYNC_PR_FIXTURE="$TMP/pr.fixture"
cat >"$AFK_SYNC_LABEL_FIXTURE" <<'EOF'
issue_10=done
issue_11=in-progress
EOF
cat >"$AFK_SYNC_PR_FIXTURE" <<'EOF'
issue_10=CLOSED
issue_11=NONE
EOF

out="$(_afk_sync_run "10,11" false)"
grep -q 'reopen' <<<"$out" && echo "  OK: fixture reopen" || { echo "  FAIL: fixture reopen" >&2; fail=1; }
grep -q 'recover' <<<"$out" && echo "  OK: fixture recover" || { echo "  FAIL: fixture recover" >&2; fail=1; }

if [[ $fail -eq 0 ]]; then
  echo "=== test-afk-state-sync PASSED ==="
  exit 0
else
  echo "=== test-afk-state-sync FAILED ===" >&2
  exit 1
fi