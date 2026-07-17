# AI PR review — AFK post-create step (verdict reuse)

Mandatory after every AFK `gh pr create`. Uses the **persisted compact review verdict** only — no second diff analysis. Blocking / missing / skipped / unknown stop squash-merge and stop the queue.

**Lock / contract:** `$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh`
**Pre-PR skill:** `$AI_DEV_OS_HOME/skills/review-requirement/SKILL.md` (same contract as `/code-review`)

---

## When

- Immediately after step 6 (`gh pr create`) — **before** merge gates
- Every AFK PR — no skip rules
- Manual PRs: `/code-review` or `/review-requirement` on demand

## Prerequisites

- `gh auth status` succeeds
- PR number and URL captured from `gh pr create`
- Persisted report at `work/review-requirement/issue-<N>-latest.md` (from step 5b)
- Full issue body available only if formatting needs AC labels (optional; prefer report text)

## Procedure

### 1. Load persisted verdict (reuse — do not re-analyze the diff)

```bash
source "$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh"
REPORT="$(_ccr_report_path "$(pwd)" <N>)"
sig="$(_ccr_ai_review_signal "$REPORT" false)"
# sig: SAFE | BLOCKING | NONE | UNKNOWN
```

| Signal | Meaning |
|--------|---------|
| `SAFE` | Pre-PR compact review passed |
| `BLOCKING` | Pre-PR found blockers |
| `NONE` | Report missing |
| `UNKNOWN` | Report present but no explicit SAFE/BLOCKING |
| `SKIPPED` | Review/posting failed after retry (step 5) |

If report missing (`NONE`): **do not** spawn a second full semantic review of the PR diff. Optionally run **one** compact `/code-review` only if the pre-PR step was clearly skipped by bug — then persist and continue. Prefer fail-closed: treat as not SAFE.

**Never** spawn parallel Standards/Spec review agents.

### 2. Format GitHub review body from persisted report

```bash
_ccr_format_github_body "$REPORT" > /tmp/ai-pr-review-body.md
```

Body must include Recommendation derived from verdict:

- `SAFE` → `✅ Safe to merge`
- `BLOCKING` / other → `⚠️ Fix before merge`

And an explicit **`### Verdict`** / **`SAFE`** or **`BLOCKING`** line for merge-signal parsers.

Write formatted body to a temp file for notify + `gh api` POST. **Source: pre-PR report only** — reuse the persisted verdict; do not re-analyze the diff.

### 3. Post PENDING review

Post review body via `gh api …/reviews` (PENDING). No inline spam for token savings.

On success: keep a copy of the review text until notify completes.

### 4. Retry on failure

If POST fails or body empty:

1. **Retry once** — reload **same** persisted report (still no new diff analysis)
2. If still failing → **skipped** path (step 5) → signal `SKIPPED`

### 5. Notify (script)

```bash
# Success (body from persisted compact report)
"$AI_DEV_OS_HOME/scripts/ai-pr-review-notify.sh" \
  --issue <N> --pr-number <PR> --pr-url "<PR URL>" \
  --review-file "/tmp/ai-pr-review-body.md"

# Skipped (after retry exhausted)
"$AI_DEV_OS_HOME/scripts/ai-pr-review-notify.sh" \
  --issue <N> --pr-number <PR> --pr-url "<PR URL>" --skipped
```

| Condition | PR comment | Issue one-liner |
|-----------|------------|-----------------|
| BLOCKING / bugs | `⚠️ AI review: fix before merge` | `⚠️ Fix before merge` |
| SAFE | (none required) | `✅ Safe to merge` |
| Skipped | `⚠️ AI review skipped` | `skipped — please review manually` |

### 6. Merge gate input

Pass `sig` into `_task_run_merge_safety`:

- **Only `SAFE` permits merge**
- `BLOCKING` | `NONE` | `SKIPPED` | `UNKNOWN` → `unsafe-ai-review` → **stop queue** (fail-closed)

### 7. Continue queue

Only after safe merge + done (orchestrator). Do not wait for human PENDING submit.

---

## Do not

- Re-analyze the git/PR diff when `issue-<N>-latest.md` exists
- Spawn parallel review agents or a second semantic pass "to be sure"
- Merge on missing/skipped/unknown/blocking verdicts
- Re-queue the issue on bugs as `done` (leave `in-progress`, stop queue)
- Post `REQUEST_CHANGES` automatically — PENDING only
- Skip review for trivial diffs
