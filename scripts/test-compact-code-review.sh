#!/usr/bin/env bash
# test-compact-code-review.sh — public-seam tests for global compact code-review workflow
# Proves: one-pass, verdict reuse, no parallel review, concise contract, fail-closed merge.
set -euo pipefail

_self="${BASH_SOURCE[0]}"
OS_REPO="$(cd "$(dirname "$_self")/.." && pwd)"
# shellcheck source=scripts/lib/compact-code-review.sh
source "$OS_REPO/scripts/lib/compact-code-review.sh"
# shellcheck source=scripts/lib/task-run-merge.sh
source "$OS_REPO/scripts/lib/task-run-merge.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
fail=0

assert_eq() {
  local got="$1" want="$2" label="$3"
  if [[ "$got" != "$want" ]]; then
    echo "FAIL: $label — got '$got', want '$want'" >&2
    fail=1
    return 1
  fi
  echo "OK: $label"
}

assert_match() {
  local label="$1" haystack="$2" needle="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "FAIL: $label — expected to contain '$needle'" >&2
    echo "  got: $haystack" >&2
    fail=1
    return 1
  fi
  echo "OK: $label"
}

assert_file_match() {
  local label="$1" file="$2" pattern="$3"
  if ! grep -qE "$pattern" "$file" 2>/dev/null; then
    echo "FAIL: $label — $file missing /$pattern/" >&2
    fail=1
    return 1
  fi
  echo "OK: $label"
}

assert_file_not_match() {
  local label="$1" file="$2" pattern="$3"
  if grep -qiE "$pattern" "$file" 2>/dev/null; then
    echo "FAIL: $label — $file must not match /$pattern/" >&2
    fail=1
    return 1
  fi
  echo "OK: $label"
}

echo "=== test-compact-code-review ==="

# --- 1. Report path convention ---
echo "--- report path ---"
path="$(_ccr_report_path "$tmpdir" 42)"
assert_eq "$path" "$tmpdir/work/review-requirement/issue-42-latest.md" "report path for issue 42"

# --- 2. Concise output contract + verdict parse ---
echo "--- concise contract + parse ---"
safe_report="$tmpdir/safe.md"
cat > "$safe_report" <<'EOF'
## Verdict
SAFE

## Requirement fit
- Met: AC1 login validation (lib/login.dart)
- Drift: none

## Issues
none

## Risks
none critical

## Standards
none critical
EOF

blocking_report="$tmpdir/blocking.md"
cat > "$blocking_report" <<'EOF'
## Verdict
BLOCKING

## Requirement fit
- Met: partial
- Drift: missing logout (lib/auth.dart)

## Issues
### [BLOCKER] null deref
- File: lib/a.dart:12
- Problem: unguarded force unwrap
- Fix: null check

## Risks
- token leak possible in logs

## Standards
none critical
EOF

verbose_bad="$tmpdir/verbose.md"
cat > "$verbose_bad" <<'EOF'
## Standards
long standards axis review without combined verdict

## Spec
long spec axis review without combined verdict
EOF

assert_eq "$(_ccr_parse_verdict "$safe_report")" "SAFE" "parse SAFE verdict"
assert_eq "$(_ccr_parse_verdict "$blocking_report")" "BLOCKING" "parse BLOCKING verdict"
assert_eq "$(_ccr_parse_verdict "$tmpdir/missing.md")" "MISSING" "missing report → MISSING"
assert_eq "$(_ccr_parse_verdict "$verbose_bad")" "UNKNOWN" "no verdict line → UNKNOWN"

assert_eq "$(_ccr_validate_report "$safe_report")" "ok" "safe report passes contract"
assert_eq "$(_ccr_validate_report "$blocking_report")" "ok" "blocking report passes contract"
val_bad="$(_ccr_validate_report "$verbose_bad")"
assert_match "verbose dual-axis fails contract" "$val_bad" "fail:"

# Concise: report must not exceed soft line budget for contract helper
long_report="$tmpdir/long.md"
{
  echo "## Verdict"
  echo "SAFE"
  echo "## Requirement fit"
  echo "- Met: x"
  echo "## Issues"
  echo "none"
  echo "## Risks"
  echo "none"
  echo "## Standards"
  echo "none"
  # pad to exceed budget
  i=0
  while [[ $i -lt 80 ]]; do
    echo "- padding line $i that should not appear in a compact review"
    i=$((i + 1))
  done
} > "$long_report"
assert_match "long report fails concise budget" "$(_ccr_validate_report "$long_report")" "fail:too-long"

# --- 3. One-pass policy (no parallel axes / agents) ---
echo "--- one-pass policy ---"
assert_eq "$(_ccr_policy_parallel_agents)" "forbidden" "policy: parallel review agents forbidden"
assert_eq "$(_ccr_policy_review_passes)" "1" "policy: exactly one review pass"

# Skill files must not instruct parallel Standards/Spec reviewers
for skill in \
  "$OS_REPO/skills/code-review/SKILL.md" \
  "$OS_REPO/skills/review-requirement/SKILL.md" \
  "$OS_REPO/skills/work-to-pr-v2/SKILL.md" \
  "$OS_REPO/skills/work-to-pr-v2/references/ai-pr-review.md"
do
  # Forbidden: instructions that *launch* dual-axis parallel reviewers (not "never do X" prose)
  assert_file_not_match "no parallel spawn in $(basename "$(dirname "$skill")")/$(basename "$skill")" \
    "$skill" 'Spawn both sub-agents|Standards sub-agent prompt|Spec sub-agent prompt|Both axes run as \*\*parallel|run as \*\*parallel sub-agents|Send a single message with two `Agent` tool calls'
  assert_file_match "SAFE in $(basename "$skill")" "$skill" '\bSAFE\b'
  assert_file_match "BLOCKING in $(basename "$skill")" "$skill" '\bBLOCKING\b'
done

assert_file_match "code-review is one-pass" \
  "$OS_REPO/skills/code-review/SKILL.md" 'one[- ]pass|single (compact )?pass|inspect the diff once'
assert_file_match "code-review forbids parallel reviewers" \
  "$OS_REPO/skills/code-review/SKILL.md" 'Do not spawn parallel|never spawn parallel|no parallel'
assert_file_match "review-requirement reuses compact contract" \
  "$OS_REPO/skills/review-requirement/SKILL.md" 'SAFE|BLOCKING'
assert_file_match "ai-pr-review reuses persisted verdict" \
  "$OS_REPO/skills/work-to-pr-v2/references/ai-pr-review.md" \
  'do not re-analy[sz]e|no second.*diff|reuse.*verdict|persisted verdict'

# --- 4. Verdict reuse (no re-analysis — read file only) ---
echo "--- verdict reuse ---"
assert_eq "$(_ccr_reuse_verdict "$safe_report")" "SAFE" "reuse SAFE from disk"
assert_eq "$(_ccr_reuse_verdict "$blocking_report")" "BLOCKING" "reuse BLOCKING from disk"
assert_eq "$(_ccr_ai_review_signal "$safe_report" false)" "SAFE" "ai_review signal SAFE"
assert_eq "$(_ccr_ai_review_signal "$blocking_report" false)" "BLOCKING" "ai_review signal BLOCKING"
assert_eq "$(_ccr_ai_review_signal "" true)" "SKIPPED" "skipped → SKIPPED"
assert_eq "$(_ccr_ai_review_signal "$tmpdir/nope.md" false)" "NONE" "missing → NONE"
assert_eq "$(_ccr_ai_review_signal "$verbose_bad" false)" "UNKNOWN" "unknown verdict → UNKNOWN"

# GitHub body is a transform of the persisted report (reuse)
gh_body="$(_ccr_format_github_body "$safe_report")"
assert_match "github body includes SAFE" "$gh_body" "SAFE"
assert_match "github body has Recommendation" "$gh_body" "Safe to merge"
gh_block="$(_ccr_format_github_body "$blocking_report")"
assert_match "github body blocking rec" "$gh_block" "Fix before merge"

# --- 5. Fail-closed merge safety ---
echo "--- fail-closed merge ---"
assert_eq "$(_ccr_merge_permitted SAFE)" "yes" "only SAFE permits merge"
assert_eq "$(_ccr_merge_permitted BLOCKING)" "no" "BLOCKING stops"
assert_eq "$(_ccr_merge_permitted SKIPPED)" "no" "SKIPPED stops"
assert_eq "$(_ccr_merge_permitted NONE)" "no" "NONE stops"
assert_eq "$(_ccr_merge_permitted UNKNOWN)" "no" "UNKNOWN stops"
assert_eq "$(_ccr_merge_permitted "")" "no" "empty stops"

# Integrate with task-run merge gate
sig="$(_ccr_ai_review_signal "$safe_report" false)"
assert_eq "$(_task_run_merge_safety MERGEABLE SUCCESS "$sig" dev "issue/42-x")" "safe" \
  "merge safe when compact verdict SAFE"

sig_b="$(_ccr_ai_review_signal "$blocking_report" false)"
assert_eq "$(_task_run_merge_safety MERGEABLE SUCCESS "$sig_b" dev "issue/42-x")" "unsafe-ai-review" \
  "merge blocked when compact verdict BLOCKING"

for bad in NONE SKIPPED UNKNOWN; do
  assert_eq "$(_task_run_merge_safety MERGEABLE SUCCESS "$bad" dev "issue/42-x")" "unsafe-ai-review" \
    "merge fail-closed on $bad"
  assert_eq "$(_task_run_queue_action unsafe-ai-review)" "stop-unsafe" \
    "queue stop on unsafe-ai-review ($bad)"
done

# UNKNOWN from report must not merge even if checks green
sig_u="$(_ccr_ai_review_signal "$verbose_bad" false)"
assert_eq "$sig_u" "UNKNOWN" "verbose report yields UNKNOWN signal"
assert_eq "$(_task_run_merge_safety MERGEABLE SUCCESS "$sig_u" dev "issue/42-x")" "unsafe-ai-review" \
  "UNKNOWN signal is fail-closed at merge"

# --- 6. Surface docs mention compact one-pass (manifest / migration / templates) ---
echo "--- surfaces ---"
assert_file_match "MANIFEST lists code-review skill or compact review" \
  "$OS_REPO/skills/MANIFEST.yaml" 'code-review|review-requirement'
assert_file_match "migration mentions compact review" \
  "$OS_REPO/docs/MATT-POCOCK-MIGRATION.md" 'compact|one-pass|SAFE|BLOCKING'
assert_file_match "project template AGENTS mentions compact or SAFE review" \
  "$OS_REPO/templates/project-starter/AGENTS.md" 'compact code.review|SAFE|code-review'

[[ "$fail" -eq 0 ]] || { echo "=== FAILED ==="; exit 1; }
echo "=== ALL OK ==="
echo "All compact-code-review tests passed."
