---
name: code-review
description: >
  Compact one-pass code review of a diff — requirement fit, correctness/bugs,
  critical risks/security, and only critical documented standards. Single combined
  SAFE|BLOCKING verdict. No parallel Standards/Spec agents. Use for /code-review,
  review since a fixed point, pre-merge review, or when implement asks for review.
---

# Code Review (compact one-pass)

**Global review SSOT for ADS-bound work.** Replaces parallel Standards + Spec reviewer agents with **one** compact pass over the diff.

| Policy | Value |
|--------|--------|
| Review passes | **1** — inspect the diff once |
| Parallel review agents | **Forbidden** — never spawn parallel Standards/Spec sub-agents |
| Verdict | Explicit **`SAFE`** or **`BLOCKING`** only |
| Style nits | Skip |
| Tooling-enforced checks | Skip (linters, formatters, CI already own them) |
| Token budget | Short report; no essay |

Shared contract helpers: `$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh`
AFK alias of the same contract: `/review-requirement` (persist + merge reuse).

## When to run

| Context | Trigger |
|---------|---------|
| **Direct** | `/code-review`, "review since X", post-`/implement` review |
| **AFK pre-PR** | Prefer `/review-requirement` (same contract; persists for merge) |
| **Manual** | Before opening a PR |

## Inputs

1. **Fixed point** — commit/branch/tag/`dev`/`main` (three-dot: `git diff <fp>...HEAD`). If missing, ask once.
2. **Requirement source** (first match):
   - Issue refs in commits / `--issue N` / issue tracker doc
   - `work/requirement-lock.md` when `status: approved`
   - User path to PRD/spec
   - Session request; if none → note "no spec" and still review correctness/risks (cannot be SAFE for AFK merge without requirement fit when issue-bound)
3. **Standards sources** (critical only): `docs/agents/engineering-standards.md`, `CODING_STANDARDS.md`, `CONTRIBUTING.md` when present. **Do not** paste full smell catalogs into the report.

## Process (one pass)

### 1. Pin + collect (once)

```bash
git rev-parse <fixed-point>   # must resolve
git diff <fixed-point>...HEAD
git log <fixed-point>..HEAD --oneline
```

Empty diff → stop with "No changes to review". **Do not** spawn reviewers.

### 2. Single compact review (no parallel agents)

**Do not spawn parallel** Standards and Spec sub-agents. **Do not** run two review passes.

Either:

- Review **in this session** (preferred for small diffs), or
- Spawn **at most one** read-only subagent with the brief below

**Cover only:**

| Dimension | Check |
|-----------|--------|
| Requirement fit | Missing/partial AC; scope creep; wrong behaviour |
| Correctness / bugs | Logic errors, regressions, null/edge breaks |
| Critical risks / security | Secrets, authz holes, data loss, unsafe defaults |
| Critical documented standards | Only hard project rules that apply to this diff |

**Skip:** style, naming nits, formatter issues, anything CI/linters already enforce, speculative refactors, full Fowler smell tours.

### 3. Write concise combined report

```markdown
## Verdict
SAFE | BLOCKING

## Requirement fit
- Met: …
- Drift: … (file:line) | none

## Issues
none | ### [BLOCKER] … / ### [WARN] …

## Risks
none critical | short bullets

## Standards
none critical | cite rule + file only if blocking
```

Hard limit: keep under ~60 lines. No separate `## Standards` / `## Spec` dual-axis dumps.

### Severity → verdict

| Finding | Verdict |
|---------|---------|
| Any critical bug, security issue, or requirement miss | **BLOCKING** |
| Only non-critical notes | **SAFE** (list under Issues as NOTE if needed) |
| Empty/unknown | Not SAFE — treat as **BLOCKING** or do not claim SAFE |

### 4. Persist when issue-bound (AFK / `--issue`)

```bash
# shellcheck source=scripts/lib/compact-code-review.sh
source "$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh"
out="$(_ccr_report_path "$(pwd)" <N>)"
mkdir -p "$(dirname "$out")"
# write report to $out
```

Downstream **must** reuse this file:

- GitHub PR review body via `_ccr_format_github_body` — **no second diff analysis**
- Merge gate via `_ccr_ai_review_signal` → only **SAFE** permits auto-merge

### 5. Present to user

One short summary + the report. End with the single line:

```text
Verdict: SAFE | BLOCKING
```

## Merge safety (fail-closed)

Only explicit **SAFE** permits AFK auto-merge. `BLOCKING`, missing report (`NONE`), `SKIPPED`, `UNKNOWN`, or empty → **stop** — do not merge.

```bash
sig="$(_ccr_ai_review_signal "$out" false)"
# feed $sig into _task_run_merge_safety …
```

## Never

- Spawn parallel Standards/Spec (or any dual) review agents
- Re-read/re-analyze the full diff for GitHub PR review when a persisted verdict exists
- Emit style-only commentary as blockers
- Claim SAFE without an explicit `## Verdict` / `SAFE` line
- Approve auto-merge on missing/skipped/unknown verdicts

## Relationship to other skills

| Skill | Role |
|-------|------|
| `pr-readiness-check` | Mechanical: tests, build, AC checkboxes, secrets scan |
| `review-requirement` | Same compact contract; AFK pre-PR + persist path |
| `work-to-pr-v2` AI PR step | Formats **persisted** report only |
| Matt parallel two-axis review | **Superseded** on ADS-bound projects by this skill |

SSOT: `$AI_DEV_OS_HOME/skills/code-review/SKILL.md`
