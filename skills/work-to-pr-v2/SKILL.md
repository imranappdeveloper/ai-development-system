---
name: work-to-pr-v2
description: >
  Improved work-to-pr — issue branch per ticket, PR into dev, spec preflight, PR readiness
  gate, auto AI PR review, safe squash-merge after gates, done only after merge, refresh
  local dev from origin/dev. Strictly sequential under task-run (local tmux AFK).
  Use after /plan-to-issue-v2 or standalone.
---

# Work to PR v2

Process GitHub issues autonomously under **local tmux AFK**. Human is not in the merge loop when gates pass; agent **squash-merges** into `dev` only when safe.

**Called by:** `task-run` (local AFK) spawns a subagent per issue to run this skill's **Per-issue loop**. Do not skip steps when invoked from `task-run`.

**Prerequisite:** `/setup-project-agents` must have run. Read `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md`, `docs/agents/domain.md`, and `docs/agents/engineering-standards.md` (if present) before starting.

Ensure `done` and `in-progress` labels exist (see `docs/agents/triage-labels.md`).

## Issue state machine

```
ready-for-agent → in-progress → done
                      ↓
                  needs-info
```

| Label | Meaning |
|---|---|
| `in-progress` | Agent claimed; branch/PR work not yet merged |
| `done` | **PR squash-merged into `dev`.** Unblocks dependents. |
| `pr-open` | Legacy — repair on state sync |

**Mark `done` only after merge** — not when the PR is created.

## Invocation

```
/work-to-pr-v2 43                      # single issue
/work-to-pr-v2 42                      # all unblocked children of epic #42 (sequential)
/work-to-pr-v2 42 --lean               # stamp-based preflight skip
/work-to-pr-v2 42 --continue           # state sync + resume queue
/work-to-pr-v2 42 --continue --lean
/work-to-pr-v2 --ready                 # all ready-for-agent (sequential; no parallel batch)
```

## Startup

1. Read `docs/agents/issue-tracker.md` and `docs/agents/triage-labels.md` once at session start — **do not** reload full `docs/agents/*` per issue when a context pack exists
2. Read **`work/requirement-lock.md`** when epic or issues reference it (default path SSOT)
3. Fetch target issues (epic children or `--ready`)
4. Filter children by `## Parent` when an epic number is given
5. **State sync + recovery** (always — run script before building execution queue):

```bash
"$AI_DEV_OS_HOME/scripts/afk-state-sync.sh" --issues <comma-separated-nums>
# Add --apply to execute gh label repairs (dry-run first if uncertain)
# Or: --epic <N> to sync all children
```

Script encapsulates PR search and label repair (`done` / `in-progress` / `pr-open`). Report its summary line — do not re-implement the table in agent context.

6. Build dependency graph from `## Blocked by` sections — **`done` = PR squash-merged** satisfies blocker (open PR does **not**)
7. Execution queue: unblocked issues labeled `ready-for-agent` only
8. Skip `ready-for-human`, `needs-info`, `done`

### Auto-infer lean

If any queue issue has a valid `## AFK preflight` stamp, enable preflight skip (see below). `--continue` always auto-infers.

## AFK preflight skip

Before full `issue-spec-review`, check whether duplicate preflight can be skipped.

### Valid stamp

`## AFK preflight` with `plan-review: READY`, `stamped-at`, `spec-sha256` (16 hex chars).

### Spec unchanged

1. `SPEC` = body text before `## AFK preflight` (trim trailing whitespace)
2. Current hash = first 16 hex chars of SHA-256 of `SPEC`
3. Skip only if hash equals stamp's `spec-sha256`

**Always** run full `issue-spec-review` when stamp missing, invalid, or hash mismatch.

TDD, `pr-readiness-check`, compact `review-requirement` (one-pass SAFE|BLOCKING), **AI PR review** (verdict reuse only), and **merge gates** are **never** skipped.

## `--continue`

Use to repair labels or resume after interruption:

1. Re-fetch epic and all children
2. Run **state sync + recovery**
3. Auto-infer lean from stamps
4. Rebuild dependency graph
5. Process remaining `ready-for-agent` issues **one at a time**

Report:

```
Continue sync: <N> done (merged), <N> reopened, <N> ready to implement
```

## Git branching

```
main  ← production releases — human merges dev → main when ready (not per task/epic)
dev   ← all issue PRs squash-merge here
issue/<N>-<short-slug>  ← one branch per issue; delete after merge
```

Rules:

- Always branch **from** `dev` (refresh from `origin/dev` first)
- Always open PRs **into** `dev` (`--base dev`)
- Never commit directly to `main` or `dev`
- **Never merge `dev` → `main`** — maintainer does that manually
- After each successful squash-merge: delete remote issue branch (optional issue comment)

## Per-issue loop

For each executable (unblocked, `ready-for-agent`) issue — **one at a time**:

**Observe telemetry (mandatory):** emit step boundaries so `observe watch` / `observe report` show pipeline progress. Use the active run from `/ads` or `task-run` — do not `run-start` per issue.

```bash
observe-event.sh emit --type step_start --step work-to-pr-v2/spec-review --step-index 1/9 --issue <N>
# ... step work ...
observe-event.sh emit --type step_end --step work-to-pr-v2/spec-review --issue <N> --duration-sec <SEC>
```

Repeat for steps 1–9 (`spec-review`, `claim`, `branch`, `implement`, `pr-readiness`, `review-requirement`, `pr-create`, `merge-gates`, `done-refresh`).

### 1. Spec review (before claim)

```bash
"$AI_DEV_OS_HOME/scripts/issue-spec-check.sh" --issue <N>
```

| Result | Action |
|---|---|
| `afk-preflight-skip: true` | Skip spec review |
| `NEEDS_SPEC` | Skip issue, continue queue |
| `READY` | Run semantic checks per `$AI_DEV_OS_HOME/skills/issue-spec-review/SKILL.md` only |

If semantic review → `NEEDS_SPEC` → skip, continue to next.

### 2. Claim

```bash
# Refresh local dev from origin/dev before branching
# (use task-run-merge helpers or: git fetch origin dev && git checkout dev && git merge --ff-only origin/dev)
git checkout dev && git pull --ff-only origin dev
gh issue edit <N> --add-label in-progress --remove-label ready-for-agent
```

### 3. Branch (sequential only)

```bash
git checkout -b issue/<N>-<short-slug>
```

**Do not** use parallel worktrees under `task-run`.

### 4. Implement (subagent + TDD)

Build minimal context pack before spawning subagent:

```bash
PACK="$("$AI_DEV_OS_HOME/scripts/issue-context-pack.sh" --issue <N>)"
```

Spawn a **fresh subagent** per issue (`Task` / `invoke_subagent`).

Subagent prompt must include:

- **Context pack path** (`$PACK`)
- `docs/agents/engineering-standards.md` when present
- Instruction to follow `/tdd`
- **Working directory path** (repo root)
- Skip UI tests unless required

**Spot-check only (default — do not re-discover requirements):**

```
- Open files listed in ## Files to spot-check (or lock doc Files / components)
- Confirm they still match lock doc Current behavior; if drifted, follow issue + lock doc Agreed change
- Do NOT broad codebase exploration for requirement discovery
- Read CONTEXT.md / ADRs only when issue or lock doc references a term or decision
```

**Implementation guardrails:**

```
- Implement lock doc Agreed change literally — do not infer new product behaviour
- Match neighbouring code — same patterns, naming, structure
- Do NOT introduce clean architecture or folder restructures unless the issue requires it
- Do NOT drive-by refactor unrelated files
```

### 5. PR readiness check (before PR)

Read `$AI_DEV_OS_HOME/skills/pr-readiness-check/SKILL.md`.

If **FAIL** → subagent fix loop (max 2 retries). Still failing:

```bash
gh issue comment <N> --body "> *PR readiness failed after 2 retries.*

Branch: issue/<N>-<short-slug>
<failures>"
gh issue edit <N> --add-label needs-info --remove-label in-progress
```

Do not open PR. **Stop further processing for this issue** (orchestrator may continue other unblocked issues only if this is needs-info, not a hard failure).

### 5b. Compact requirement review (before PR) — one pass

Read `$AI_DEV_OS_HOME/skills/review-requirement/SKILL.md` (same contract as `/code-review`).

- **Inspect the diff once.** Do **not** spawn parallel Standards/Spec review agents.
- Cover: requirement fit, correctness/bugs, critical risks/security, critical documented standards only.
- Skip style and tooling-enforced checks.
- Verdict must be explicit **`SAFE`** or **`BLOCKING`**.

If **BLOCKING** → same subagent fix loop as step 5 (**shared max 2 retries**). Still failing → same `needs-info` path as step 5.

On **SAFE** → persist compact report to `work/review-requirement/issue-<N>-latest.md` for step 7 (reuse only — no second analysis):

```bash
source "$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh"
# write report to $(_ccr_report_path "$(pwd)" <N>)
```

### 6. Pull request

```bash
git push -u origin issue/<N>-<short-slug>
gh pr create --base dev \
  --title "feat: <summary> (#<N>)" \
  --body "Closes #<N>

## Acceptance criteria
<paste checkboxes, mark completed ones>"
```

Capture **PR number** and **PR URL** from `gh pr create` output.

**Do not** mark `done` yet.

### 7. AI PR review (mandatory after PR) — reuse persisted verdict

Read `$AI_DEV_OS_HOME/skills/work-to-pr-v2/references/ai-pr-review.md` and execute fully.

Summary:

1. Load `work/review-requirement/issue-<N>-latest.md` — **do not re-analyze the diff**.
2. Format GitHub body via `_ccr_format_github_body` (SAFE → Safe to merge; BLOCKING → Fix before merge).
3. Post **PENDING** GitHub review (body only; no second semantic pass).
4. On failure → **retry once** from the **same** file; if still failing → `--skipped` notify path.
5. Run notify script:

```bash
source "$AI_DEV_OS_HOME/scripts/lib/compact-code-review.sh"
REPORT="$(_ccr_report_path "$(pwd)" <N>)"
sig="$(_ccr_ai_review_signal "$REPORT" false)"   # SAFE | BLOCKING | NONE | UNKNOWN

"$AI_DEV_OS_HOME/scripts/ai-pr-review-notify.sh" \
  --issue <N> --pr-number <PR> --pr-url "<PR URL>" --review-file "<formatted-body>"
# or --skipped after retry exhausted → sig=SKIPPED
```

**AI review merge gate is fail-closed:** only explicit **`SAFE`** permits merge. `BLOCKING`, `NONE`, `SKIPPED`, and `UNKNOWN` are **unsafe-ai-review** — do not merge; **stop the queue**.

If AI review is not `SAFE` (blocking findings, skipped, missing, or unknown):

- **Do not merge**
- Comment on issue; leave `in-progress`
- **Stop the queue** (`stop-unsafe`) — do not start the next task

### 8. Safe squash-merge (gates)

Source merge helpers:

```bash
# shellcheck source=scripts/lib/task-run-merge.sh
source "$AI_DEV_OS_HOME/scripts/lib/task-run-merge.sh"
```

Collect:

| Signal | Source |
|--------|--------|
| `mergeable` | `gh pr view <PR> --json mergeable` → `MERGEABLE` / `CONFLICTING` |
| `checks` | required status checks → `SUCCESS` / `FAILURE` / `PENDING` / `NONE` if none required |
| `ai_review` | **`SAFE` only** permits merge; `BLOCKING` / `SKIPPED` / `NONE` / `UNKNOWN` → `unsafe-ai-review` (from persisted compact verdict) |
| `base` | must be `dev` |
| `head` | issue branch (never `dev`/`main`) |

```bash
safety="$(_task_run_merge_safety "$mergeable" "$checks" "$ai_review" "$base" "$head")"
action="$(_task_run_queue_action "$safety")"
```

| Result | Action |
|--------|--------|
| `safe` | `gh pr merge <PR> --squash --delete-branch` |
| `unsafe-ai-review` | Comment reason; **stop queue** — NONE/SKIPPED/UNKNOWN/BLOCKING never merge |
| `unsafe-*` | Comment reason on issue; **stop queue** — do not merge |
| forbidden `dev`→`main` | Never; treat as `unsafe-base` |

**Never merge `dev` → `main`.**

If merge command fails → **stop-failure** (stop queue).

### 9. Mark done + refresh local dev

Only after squash-merge succeeds:

```bash
gh issue edit <N> --add-label done --remove-label in-progress
# optional: task-complete comment with PR URL
```

Refresh local `dev` from `origin/dev`:

```bash
_task_run_refresh_dev "$(pwd)"
# or: git fetch origin dev && git checkout dev && git merge --ff-only origin/dev
```

Then the orchestrator may select the **next** unblocked task.

### Ambiguous spec (fallback during implement)

```bash
gh issue comment <N> --body "> *Blocked by missing spec during work.*

Need clarification on: <specific questions>"
gh issue edit <N> --add-label needs-info --remove-label in-progress
```

## Parallelism

**Disabled for AFK.** Always sequential (max 1). Do not use worktrees for parallel issue execution under `task-run`.

Standalone single-issue runs use the same sequential checkout flow.

## Release to main (human only)

When all epic children are `done` (merged), the agent **stops**. Do **not** open or merge a `dev` → `main` PR.

- Issue PRs target `dev` only
- `dev` → `main` is the maintainer's manual release cadence
- Optional one-line in the final report: "Epic #N complete on `dev` — release to `main` is manual."

## Stop conditions

- Queue empty and no new unblocked issues
- All remaining issues are `done`, `needs-info`, or blocked
- **Unsafe merge** (conflict, failed/pending required checks, blocking AI review, wrong base)
- Critical unrecoverable build/merge failure

On stop-unsafe / stop-failure: do **not** claim further issues.

## Autonomous mode

- No `AskQuestion` during execution
- Squash-merge only when gates pass
- No committing directly to `main` or `dev`
- No `dev` → `main` PRs or merges — ever

Report summary:

```
Work complete.
- Done (merged): #<list>
- Stopped unsafe: <reason or issues>
- AI reviews posted: #<list>
- Recovered stuck: #<list>
- Skipped needs-info: #<list>
```

## Skill map

| Step | Script / skill |
|---|---|
| State sync | `afk-state-sync.sh` |
| Structural preflight | `issue-spec-check.sh` |
| Semantic preflight | `issue-spec-review` |
| Context pack | `issue-context-pack.sh` |
| Implement | `tdd` |
| Pre-PR | `pr-readiness-check` → compact `review-requirement` (SAFE\|BLOCKING) |
| Post-PR | `references/ai-pr-review.md` + `_ccr_*` verdict reuse (no second diff pass) |
| Merge gates | `scripts/lib/task-run-merge.sh` |
| Dev refresh | `_task_run_refresh_dev` |
| Plan gaps | `plan-to-issue-v2` |

SSOT: `$AI_DEV_OS_HOME/skills/work-to-pr-v2/SKILL.md`
