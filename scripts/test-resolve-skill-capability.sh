#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0

echo "=== test-resolve-skill-capability ==="

mkdir -p "$TMP/matt/to-spec"
printf '%s\n' '---' 'name: to-spec' '---' >"$TMP/matt/to-spec/SKILL.md"

if out="$(HOME="$TMP/home" MATT_SKILLS_HOME="$TMP/matt" "$ROOT/scripts/resolve-skill-capability.sh" spec --json 2>/dev/null)" \
  && grep -q '"skill":"to-spec"' <<<"$out" \
  && grep -q '"available":true' <<<"$out"; then
  echo "  OK: resolves installed capability"
else
  echo "  FAIL: installed capability not resolved" >&2
  fail=1
fi

set +e
missing="$(HOME="$TMP/home" MATT_SKILLS_HOME="$TMP/matt" "$ROOT/scripts/resolve-skill-capability.sh" tickets --json 2>/dev/null)"
missing_rc=$?
set -e
if [[ "$missing_rc" -ne 0 ]] && grep -q '"skill":"to-tickets"' <<<"$missing" \
  && grep -q '"available":false' <<<"$missing"; then
  echo "  OK: reports missing capability"
else
  echo "  FAIL: missing capability result" >&2
  fail=1
fi

if ! "$ROOT/scripts/resolve-skill-capability.sh" unknown >/dev/null 2>&1; then
  echo "  OK: rejects unknown capability"
else
  echo "  FAIL: unknown capability accepted" >&2
  fail=1
fi

[[ "$fail" -eq 0 ]] || { echo "=== FAILED ==="; exit 1; }
echo "=== ALL OK ==="
