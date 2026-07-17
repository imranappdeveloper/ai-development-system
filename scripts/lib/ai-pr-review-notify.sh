#!/usr/bin/env bash
# ai-pr-review-notify.sh — parse AFK review output; post PR flag + issue one-liner
# Prefer compact ## Verdict SAFE|BLOCKING (scripts/lib/compact-code-review.sh).

_ai_pr_review_count_bugs() {
  local review_file="$1"
  local count=0
  [[ -f "$review_file" ]] || { echo 0; return; }
  # Legacy bundled review shape
  count="$(grep -cE '^### Issue [0-9]+ -- Severity: bug$' "$review_file" 2>/dev/null || true)"
  # Compact report: BLOCKER findings or explicit BLOCKING verdict
  if grep -qE '^### \[BLOCKER\]' "$review_file" 2>/dev/null; then
    local b
    b="$(grep -cE '^### \[BLOCKER\]' "$review_file" 2>/dev/null || true)"
    count=$((count + ${b:-0}))
  fi
  if grep -qE '^##[ \t]+Verdict[ \t]*$' "$review_file" 2>/dev/null; then
    local v
    v="$(awk '
      /^##[ \t]+Verdict[ \t]*$/ { show=1; next }
      show && /^## / { exit }
      show {
        gsub(/[`* \t]/, "", $0)
        if (length($0)) { print toupper($0); exit }
      }
    ' "$review_file")"
    if [[ "$v" == "BLOCKING" && "$count" -eq 0 ]]; then
      count=1
    fi
  fi
  echo "${count:-0}"
}

_ai_pr_review_recommendation() {
  local review_file="$1"
  local bugs="$2"
  local rec=""

  # Compact contract: explicit SAFE | BLOCKING wins
  if [[ -f "$review_file" ]] && grep -qE '^##[ \t]+Verdict[ \t]*$' "$review_file" 2>/dev/null; then
    local v
    v="$(awk '
      /^##[ \t]+Verdict[ \t]*$/ { show=1; next }
      show && /^## / { exit }
      show {
        gsub(/[`* \t]/, "", $0)
        if (length($0)) { print toupper($0); exit }
      }
    ' "$review_file")"
    case "$v" in
      SAFE) echo "✅ Safe to merge"; return 0 ;;
      BLOCKING) echo "⚠️ Fix before merge"; return 0 ;;
    esac
  fi

  if [[ -f "$review_file" ]]; then
    rec="$(awk '
      /^### Recommendation/ { show=1; next }
      show && /^### / { exit }
      show && /^## / { exit }
      show && NF { print; exit }
    ' "$review_file" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [[ -z "$rec" ]]; then
      rec="$(grep -E '^(✅|⚠️).*(Safe to merge|Fix before merge)' "$review_file" | head -1 | sed 's/^[[:space:]]*//')"
    fi
  fi

  if [[ "$bugs" -gt 0 ]]; then
    echo "⚠️ Fix before merge"
  elif [[ -n "$rec" ]]; then
    if [[ "$rec" == *"Fix before merge"* ]] || [[ "$rec" == *"⚠️"* ]]; then
      echo "⚠️ Fix before merge"
    elif [[ "$rec" == *"Safe to merge"* ]] || [[ "$rec" == *"✅"* ]]; then
      echo "✅ Safe to merge"
    else
      echo "$rec"
    fi
  else
    # Fail-closed when no explicit safe signal
    echo "⚠️ Fix before merge"
  fi
}

_ai_pr_review_issue_body() {
  local pr_url="$1"
  local ai_line="$2"
  cat <<EOF
> *PR opened — merge gates next (local AFK).*

${pr_url}

AI review: ${ai_line}

Agent squash-merges into dev only when conflict-free, required checks pass, and AI review is not blocking. done is applied only after merge; dependents unblock after merge.
EOF
}

_ai_pr_review_post_notifications() {
  local issue="$1"
  local pr_number="$2"
  local pr_url="$3"
  local review_file="${4:-}"
  local skipped="${5:-false}"

  local bugs=0 ai_line body

  if [[ "$skipped" == "true" ]]; then
    ai_line="skipped — please review manually"
    gh pr comment "$pr_number" --body "⚠️ **AI review skipped** — please review this PR manually." >/dev/null
  else
    bugs="$(_ai_pr_review_count_bugs "$review_file")"
    ai_line="$(_ai_pr_review_recommendation "$review_file" "$bugs")"
    if [[ "$bugs" -gt 0 ]]; then
      gh pr comment "$pr_number" --body "⚠️ **AI review: fix before merge** — ${bugs} bug(s) found. See the PENDING review on the Files tab." >/dev/null
    fi
  fi

  body="$(_ai_pr_review_issue_body "$pr_url" "$ai_line")"
  gh issue comment "$issue" --body "$body" >/dev/null

  echo "bugs=${bugs} ai_review=${ai_line}"
}