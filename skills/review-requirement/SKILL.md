---
name: review-requirement
description: >
  Compact one-pass semantic review — requirement fit, bugs, critical risks, critical
  standards only. Explicit SAFE|BLOCKING. Persists verdict for GitHub PR review and AFK
  merge without re-analyzing the diff. Chained pre-PR in AFK; same contract as /code-review.
---

# Review Requirement (compact one-pass)

Semantic review layer using the **global compact code-review contract**. **Does not replace** `pr-readiness-check` — runs after it in AFK and skips mechanical checks pr-readiness already owns.

| Policy | Value |
|--------|--------|
| Review passes | **1** — inspect the diff once |
| Parallel review agents | **Forbidden** |
| Verdict | **`SAFE`** or **`BLOCKING`** (never soft PASS/FAIL alone) |
| Reuse | Persist → AI PR review + merge gate read the same file |

Helpers: `$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh`
Direct-lane twin: `$AI_DEV_OS_HOME/skills/code-review/SKILL.md`

## When to run

| Context | Trigger |
|---------|---------|
| **AFK pre-PR** | Mandatory in `/work-to-pr-v2` after `pr-readiness-check` PASS, before `gh pr create` |
| **Standalone** | `/review-requirement` during direct coding (no PR required) |
| **Manual pre-PR** | `/review-requirement --issue N` |

## Requirement source (waterfall)

Always read at start when present:

- `CONTEXT.md`
- `docs/agents/engineering-standards.md` (critical rules only)

Requirement text — first match wins:

1. **`--issue N`** — GitHub issue body (`## What to build`, `## Acceptance criteria`)
2. **`work/requirement-lock.md`** — when `status: approved` and no `--issue`
3. **Session** — user request in current conversation
4. **Fail-closed** — if none yield a requirement, ask one clarifying question; do not invent a spec

When an issue has `## Requirement lock`, also load the named section from `work/requirement-lock.md`.

## Do NOT repeat (pr-readiness-check owns these)

Skip entirely if `pr-readiness-check` already passed in this issue loop:

- Running tests or build
- Checkbox AC audit (implemented? tested?)
- File-level scope list, secrets scan, debug/TODO scan
- Full `engineering-standards.md` table mechanical rules

This skill owns **semantic** compact review only:

- Requirement **intent** vs implementation
- Code **outside** requirement (scope creep)
- **Bugs**, logic errors, regressions
- **Critical** security/perf risks
- **Critical** documented standards only (not style)

Skip style commentary and anything tooling already enforces.

## Invocation

```
/review-requirement
/review-requirement --issue <N>
/review-requirement --strict
/review-requirement --branch <name>
```

| Flag | Behavior |
|------|----------|
| _(default)_ | Local uncommitted diff |
| `--issue N` | Requirement from issue #N; persist path for that issue |
| `--strict` | WARN findings also yield **BLOCKING** |
| `--branch name` | Diff of branch vs merge-base with `dev` |

## Step 1 — Collect inputs (once)

1. Resolve requirement per waterfall
2. Collect diff once:
   - Default: working tree vs `HEAD`
   - `--branch` / AFK: `git diff dev...<branch>`
3. Empty diff → "No changes to review" and stop (**not** SAFE for merge)

## Step 2 — One compact review pass

**Do not spawn parallel** Standards/Spec agents. **Do not** run a second full review later for GitHub.

Either review in-session or spawn **at most one** read-only subagent. Brief: requirement text + diff paths + cover requirement fit, bugs, critical risks, critical standards only; skip style/tooling; return the report format below under 60 lines.

### Report format (required)

```markdown
## Verdict
SAFE | BLOCKING

## Requirement fit
- Met: ...
- Drift: ... (file:line) | none

## Issues
none | ### [BLOCKER] title ...

## Risks
none critical | ...

## Standards
none critical | ...
```

### Severity → verdict

| Severity | AFK / `--strict` | Standalone default |
|----------|------------------|--------------------|
| `BLOCKER` | **BLOCKING** | Show + fix steps |
| `WARN` | **BLOCKING** if `--strict`, else note under SAFE | Show + fix |
| `NOTE` | Never alone forces BLOCKING | Show only |

**Verdict:** **BLOCKING** if any BLOCKER (or WARN when `--strict`). Otherwise **SAFE**.

## Step 3 — Outcomes

### SAFE

```
Requirement review: SAFE
- Source: <issue #N | lock | session>
- Blockers: 0
```

AFK → persist (step 4) → `gh pr create`. Standalone → show report.

### BLOCKING

**AFK:** Return to implement subagent with blocker list + fix hints. Re-run `pr-readiness-check` then `review-requirement`. **Shared max 2 retries**. Still failing → `needs-info`, skip PR.

**Standalone:** Full report with Problem + Fix. User fixes and re-runs.

## Step 4 — Persist (AFK / `--issue`)

```bash
source "$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh"
out="$(_ccr_report_path "$(pwd)" <N>)"
mkdir -p "$(dirname "$out")"
# write compact report → $out
```

Also acceptable: `work/review-requirement/issue-<N>-<timestamp>.md` plus copy/symlink to `issue-<N>-latest.md`.

**Post-PR AI review and merge gate read this file only** — **do not re-analyze the diff**. Signal:

```bash
sig="$(_ccr_ai_review_signal "$out" false)"   # SAFE | BLOCKING | NONE | UNKNOWN
```

Only **SAFE** permits auto-merge. `NONE` / `SKIPPED` / `UNKNOWN` / `BLOCKING` → fail-closed stop.

## Never

- Parallel Standards/Spec review agents
- Second full semantic pass at AI PR review time when latest report exists
- Style-only BLOCKING
- Auto-merge without explicit SAFE in the persisted report

SSOT: `$AI_DEV_OS_HOME/skills/review-requirement/SKILL.md`
