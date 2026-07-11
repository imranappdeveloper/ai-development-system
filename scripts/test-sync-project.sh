#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/scripts/sync-project.sh"
fail=0

echo "=== test-sync-project ==="

help="$($SCRIPT --help)"
grep -q -- '--pull-project' <<<"$help" \
  && echo "  OK: project pull is explicit" \
  || { echo "  FAIL: --pull-project missing" >&2; fail=1; }

grep -q 'PULL_PROJECT=false' "$SCRIPT" \
  && echo "  OK: project pull defaults off" \
  || { echo "  FAIL: project pull must default off" >&2; fail=1; }

if grep -q -- '--verbose' <<<"$help" && grep -q 'VERBOSE=false' "$SCRIPT"; then
  echo "  OK: compact output defaults on"
else
  echo "  FAIL: compact/verbose output contract missing" >&2
  fail=1
fi

grep -q 'resolve-skill-capability.sh' "$SCRIPT" \
  && echo "  OK: Matt capabilities checked" \
  || { echo "  FAIL: Matt capability check missing" >&2; fail=1; }

if ! grep -q '/setup-project-agents' "$SCRIPT"; then
  echo "  OK: legacy setup recommendation removed"
else
  echo "  FAIL: legacy setup recommendation remains" >&2
  fail=1
fi

bash -n "$SCRIPT" \
  && echo "  OK: shell syntax" \
  || { echo "  FAIL: shell syntax" >&2; fail=1; }

[[ "$fail" -eq 0 ]] || { echo "=== FAILED ==="; exit 1; }
echo "=== ALL OK ==="
