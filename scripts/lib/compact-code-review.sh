#!/usr/bin/env bash
# compact-code-review.sh — public seams for the global compact code-review workflow
#
# One pass over the diff. Explicit SAFE | BLOCKING verdict. Persist once; reuse for
# GitHub PR review + local AFK merge without re-analyzing. Fail-closed merge.
#
# Sourced by skills (agent guidance) and unit tests. No network.

# Soft line budget for concise reports (excluding blank lines is not required —
# total lines including content). Style-only essays fail the contract.
_CCR_MAX_LINES=60

# Persisted report path for AFK issue N (also used by direct /code-review when --issue set).
# Args: project_root issue_number
_ccr_report_path() {
  local root="${1:-.}"
  local issue="$2"
  echo "${root%/}/work/review-requirement/issue-${issue}-latest.md"
}

# Parse ## Verdict → SAFE | BLOCKING | UNKNOWN | MISSING
# Args: report_file
_ccr_parse_verdict() {
  local f="${1:-}"
  if [[ -z "$f" || ! -f "$f" ]]; then
    echo "MISSING"
    return 0
  fi
  local v
  v="$(awk '
    BEGIN { ign=0 }
    /^##[ \t]+Verdict[ \t]*$/ { show=1; next }
    show && /^## / { exit }
    show {
      line=$0
      gsub(/^[ \t]+|[ \t]+$/, "", line)
      if (line == "") next
      # Allow **SAFE**, `SAFE`, SAFE
      gsub(/[`*]/, "", line)
      print toupper(line)
      exit
    }
  ' "$f")"
  case "$v" in
    SAFE|BLOCKING) echo "$v" ;;
    *) echo "UNKNOWN" ;;
  esac
}

# Reuse persisted verdict without re-analyzing the diff (read-only file parse).
_ccr_reuse_verdict() {
  _ccr_parse_verdict "${1:-}"
}

# Map report (+ optional skip flag) → merge ai_review token.
# Args: report_file [skipped=false]
# Prints: SAFE | BLOCKING | SKIPPED | NONE | UNKNOWN
_ccr_ai_review_signal() {
  local f="${1:-}"
  local skipped="${2:-false}"
  if [[ "$skipped" == "true" || "$skipped" == "1" ]]; then
    echo "SKIPPED"
    return 0
  fi
  if [[ -z "$f" || ! -f "$f" ]]; then
    echo "NONE"
    return 0
  fi
  local v
  v="$(_ccr_parse_verdict "$f")"
  case "$v" in
    SAFE) echo "SAFE" ;;
    BLOCKING) echo "BLOCKING" ;;
    MISSING) echo "NONE" ;;
    *) echo "UNKNOWN" ;;
  esac
}

# Validate concise combined report contract.
# Prints: ok | fail:<reason>
_ccr_validate_report() {
  local f="${1:-}"
  if [[ -z "$f" || ! -f "$f" ]]; then
    echo "fail:missing"
    return 0
  fi

  local lines
  lines="$(wc -l < "$f" | tr -d ' ')"
  if [[ "${lines:-0}" -gt "$_CCR_MAX_LINES" ]]; then
    echo "fail:too-long"
    return 0
  fi

  # Dual-axis parallel report shape is rejected (Standards + Spec without combined Verdict).
  if grep -qE '^##[ \t]+Standards[ \t]*$' "$f" \
    && grep -qE '^##[ \t]+Spec[ \t]*$' "$f" \
    && ! grep -qE '^##[ \t]+Verdict[ \t]*$' "$f"; then
    echo "fail:parallel-axes"
    return 0
  fi

  local v
  v="$(_ccr_parse_verdict "$f")"
  case "$v" in
    SAFE|BLOCKING) ;;
    MISSING) echo "fail:missing"; return 0 ;;
    *) echo "fail:no-verdict"; return 0 ;;
  esac

  # Required short sections (token-efficient combined report)
  for sec in "Requirement fit" Issues Risks Standards; do
    if ! grep -qE "^##[ \t]+${sec}[ \t]*$" "$f"; then
      echo "fail:missing-section:${sec// /_}"
      return 0
    fi
  done

  echo "ok"
}

# Global policy constants (testable)
_ccr_policy_parallel_agents() {
  echo "forbidden"
}

_ccr_policy_review_passes() {
  echo "1"
}

# Only explicit SAFE permits auto-merge.
# Args: ai_review_signal
# Prints: yes | no
_ccr_merge_permitted() {
  local sig="${1:-}"
  case "$sig" in
    SAFE) echo "yes" ;;
    *) echo "no" ;;
  esac
}

# Format a short GitHub PENDING review body from a persisted compact report.
# Does not re-read the git diff — transform only.
# Args: report_file
_ccr_format_github_body() {
  local f="${1:-}"
  local v rec fit issues risks
  v="$(_ccr_parse_verdict "$f")"
  case "$v" in
    SAFE) rec="✅ Safe to merge" ;;
    BLOCKING) rec="⚠️ Fix before merge" ;;
    *) rec="⚠️ Fix before merge" ;;
  esac

  fit="$(awk '
    /^##[ \t]+Requirement fit[ \t]*$/ { show=1; next }
    show && /^## / { exit }
    show { print }
  ' "$f" 2>/dev/null || true)"
  issues="$(awk '
    /^##[ \t]+Issues[ \t]*$/ { show=1; next }
    show && /^## / { exit }
    show { print }
  ' "$f" 2>/dev/null || true)"
  risks="$(awk '
    /^##[ \t]+Risks[ \t]*$/ { show=1; next }
    show && /^## / { exit }
    show { print }
  ' "$f" 2>/dev/null || true)"

  cat <<EOF
## Summary
Compact one-pass review (persisted verdict reused — no second diff analysis).

### What changed
See requirement fit below.

### Requirement fit
${fit:-_(none)_}

### Issues
${issues:-none}

### Risks
${risks:-none}

### Recommendation
${rec}

### Verdict
${v}
EOF
}
