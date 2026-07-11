#!/usr/bin/env bash
# verify-catalog.sh — live manifest metadata matches the catalog and README
# Usage: ./scripts/verify-catalog.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

INDEX="INDEX.md"
README="README.md"
MANIFEST="skills/MANIFEST.yaml"
WORKFLOW_REGISTRY="workflows/WORKFLOW-REGISTRY.yaml"
FAIL=0

fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
pass() { echo "  PASS: $1"; }

echo "=== verify-catalog: live manifest vs catalog ==="

for required_file in "$INDEX" "$README" "$MANIFEST" "$WORKFLOW_REGISTRY"; do
  [[ -f "$required_file" ]] || fail "$required_file not found"
done
[[ "$FAIL" -eq 0 ]] || exit 1

PLATFORM_VERSION="$(sed -nE 's/^platform_version:[[:space:]]*"?([^"[:space:]]+)"?.*/\1/p' "$MANIFEST" | head -1)"
MANIFEST_SKILL_COUNT="$(awk '/^required:/{p=1; next} p && /^  - /{count++} END{print count+0}' "$MANIFEST")"

[[ -n "$PLATFORM_VERSION" ]] \
  && pass "manifest platform_version=$PLATFORM_VERSION" \
  || fail "skills/MANIFEST.yaml missing platform_version"

INDEX_VERSION="$(sed -nE 's/^\| version \| \*\*([^*]+)\*\* \|/\1/p' "$INDEX" | head -1)"
README_VERSION="$(sed -nE 's/^\| version \| \*\*([^*]+)\*\* \|/\1/p' "$README" | head -1)"
INDEX_SKILL_COUNT="$(sed -nE 's/^\| bundled_skills \| ([0-9]+) \|/\1/p' "$INDEX" | head -1)"
README_SKILL_COUNT="$(sed -nE 's/^\| bundled_skills \| ([0-9]+) \|/\1/p' "$README" | head -1)"

[[ "$INDEX_VERSION" == "$PLATFORM_VERSION" ]] \
  && pass "INDEX.md version matches manifest" \
  || fail "INDEX.md version=${INDEX_VERSION:-missing}; manifest=$PLATFORM_VERSION"
[[ "$README_VERSION" == "$PLATFORM_VERSION" ]] \
  && pass "README.md version matches manifest" \
  || fail "README.md version=${README_VERSION:-missing}; manifest=$PLATFORM_VERSION"
[[ "$INDEX_SKILL_COUNT" == "$MANIFEST_SKILL_COUNT" ]] \
  && pass "INDEX.md bundled_skills=$MANIFEST_SKILL_COUNT" \
  || fail "INDEX.md bundled_skills=${INDEX_SKILL_COUNT:-missing}; manifest count=$MANIFEST_SKILL_COUNT"
[[ "$README_SKILL_COUNT" == "$MANIFEST_SKILL_COUNT" ]] \
  && pass "README.md bundled_skills=$MANIFEST_SKILL_COUNT" \
  || fail "README.md bundled_skills=${README_SKILL_COUNT:-missing}; manifest count=$MANIFEST_SKILL_COUNT"

OPERATIONAL_PATH_COUNT="$(awk '/^operational_paths:/{p=1; next} /^workflows:/{p=0} p && /^  [a-z-]+:/{count++} END{print count+0}' "$WORKFLOW_REGISTRY")"
DEFINED_OPERATIONAL_PATHS="$(awk '/^operational_paths:/{p=1; next} /^workflows:/{p=0} p && /^  [a-z-]+:/{gsub(/:$/, "", $1); print $1}' "$WORKFLOW_REGISTRY" | sort | tr '\n' ' ' | sed 's/ $//')"
EXPECTED_OPERATIONAL_PATHS="bug change kickoff release-maintenance"
WORKFLOW_COUNT="$(awk '/^workflows:/{p=1; next} p && /^  WF-[A-Z-]+:/{count++} END{print count+0}' "$WORKFLOW_REGISTRY")"
MAPPED_WORKFLOW_COUNT="$(grep -c '^    operational_path:' "$WORKFLOW_REGISTRY" || true)"
INVALID_PATH_COUNT="$(sed -nE 's/^    operational_path:[[:space:]]*([^[:space:]]+).*/\1/p' "$WORKFLOW_REGISTRY" \
  | grep -vcE '^(kickoff|change|bug|release-maintenance)$' || true)"

[[ "$OPERATIONAL_PATH_COUNT" -eq 4 ]] \
  && pass "operational_paths=4" \
  || fail "operational_paths=$OPERATIONAL_PATH_COUNT; expected 4"
[[ "$DEFINED_OPERATIONAL_PATHS" == "$EXPECTED_OPERATIONAL_PATHS" ]] \
  && pass "operational path names are canonical" \
  || fail "operational paths='$DEFINED_OPERATIONAL_PATHS'; expected '$EXPECTED_OPERATIONAL_PATHS'"
[[ "$MAPPED_WORKFLOW_COUNT" -eq "$WORKFLOW_COUNT" ]] \
  && pass "all workflow aliases map to an operational path" \
  || fail "mapped workflows=$MAPPED_WORKFLOW_COUNT; workflow aliases=$WORKFLOW_COUNT"
[[ "$INVALID_PATH_COUNT" -eq 0 ]] \
  && pass "workflow aliases use supported operational paths" \
  || fail "$INVALID_PATH_COUNT workflow aliases use unsupported operational paths"

# Count active playbook registries (exclude scaffold and meta skills)
REGISTRY_COUNT=0
while IFS= read -r registry; do
  base="$(basename "$(dirname "$registry")")"
  [[ "$base" == "_contract-scaffold" ]] && continue
  [[ "$base" == meta-* ]] && continue
  REGISTRY_COUNT=$((REGISTRY_COUNT + 1))
done < <(grep -l '^status: active' playbooks/*/registry.yaml 2>/dev/null || true)

INDEX_COUNT="$(sed -nE 's/^\| active_playbooks \| ([0-9]+) \|/\1/p' "$INDEX" | head -1)"

if [[ -z "$INDEX_COUNT" ]]; then
  fail "INDEX.md missing active_playbooks field"
else
  if [[ "$INDEX_COUNT" -eq "$REGISTRY_COUNT" ]]; then
    pass "active_playbooks=$INDEX_COUNT matches registry count=$REGISTRY_COUNT"
  else
    fail "active_playbooks=$INDEX_COUNT but registry count=$REGISTRY_COUNT"
    echo "  Active registries:"
    grep -l '^status: active' playbooks/*/registry.yaml 2>/dev/null \
      | grep -v '_contract-scaffold' \
      | grep -v 'meta-' \
      | sed 's/^/    /' || true
  fi
fi

echo "=== Summary: verify-catalog — FAIL=$FAIL ==="
[[ "$FAIL" -eq 0 ]] && exit 0 || exit 1
