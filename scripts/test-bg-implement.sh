#!/usr/bin/env bash
# test-bg-implement.sh — verification checks for background implement runner
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export AI_DEV_OS_HOME="$ROOT"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail=0
assert() {
  local desc="$1"
  local got="$2"
  local want="$3"
  if [[ "$got" == "$want" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (got='$got' want='$want')" >&2
    fail=1
  fi
}

assert_match() {
  local desc="$1"
  local got="$2"
  local pat="$3"
  if [[ "$got" =~ $pat ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (got='$got' ~ /$pat/)" >&2
    fail=1
  fi
}

assert_file() {
  local desc="$1"
  local path="$2"
  if [[ -f "$path" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (missing $path)" >&2
    fail=1
  fi
}

assert_exec() {
  local desc="$1"
  local path="$2"
  if [[ -x "$path" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (not executable: $path)" >&2
    fail=1
  fi
}

echo "=== test-bg-implement ==="

# --- Public entrypoints exist ---
assert_file "bg-implement.sh exists" "$ROOT/scripts/bg-implement.sh"
assert_exec "bg-implement.sh executable" "$ROOT/scripts/bg-implement.sh"
assert_file "bg-implement skill definition exists" "$ROOT/skills/bg-implement/SKILL.md"

# --- Help output verification ---
help_out="$("$ROOT/scripts/bg-implement.sh" --help 2>&1 || true)"
assert_match "help mentions Background Implement" "$help_out" "Background Implement"
assert_match "help mentions sequential" "$help_out" "Sequential"
assert_match "help mentions squash-merge" "$help_out" "squash-merge"

# --- Manifest registration verification ---
manifest_content="$(cat "$ROOT/skills/MANIFEST.yaml")"
assert_match "manifest includes bg-implement in retained_ads_utilities" "$manifest_content" "bg-implement"

# --- CLI installer verification ---
install_content="$(cat "$ROOT/scripts/install-cli.sh")"
assert_match "install script chmods bg-implement.sh" "$install_content" "bg-implement.sh"
assert_match "install script symlinks bg-implement.sh" "$install_content" "bg-implement"

echo ""
if [[ $fail -eq 0 ]]; then
  echo "All verification tests PASSED!"
  exit 0
else
  echo "Some verification tests FAILED!"
  exit 1
fi
