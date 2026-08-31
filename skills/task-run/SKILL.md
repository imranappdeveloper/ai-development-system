---
name: task-run
description: >
  AFK task manager — state sync, dependency queue, delegates each issue to full
  work-to-pr-v2 (spec review, TDD, PR readiness, PR, AI PR review, safe squash-merge,
  done after merge). Local tmux only. Strictly sequential (one at a time).
  Never ask questions.
---

# Task Run — AFK Task Manager (local tmux)

Started **locally** by `task-run-local.sh` — tmux + **agy** (Antigravity / Gemini CLI). You are the **orchestrator**, not the implementer.

**Core rules:**

- Tasks run **strictly one at a time** (no parallel worktrees).
- Per task: test + review → open PR to `dev` → verify conflict-free + required CI/checks + no blocking AI review finding → **squash-merge safely** → **mark `done` only after merge** → **refresh local `dev` from `origin/dev`** → select next task.
- **Stop the queue** on any unsafe merge or failure.
- **Never merge `dev` → `main`.**

---

## Prerequisites

- Issues published via `/plan-to-issue-v2` (lock-doc path — canonical)
- Epic/issues reference `work/requirement-lock.md` when using default path
- Labels: `ready-for-agent`; bodies: `## Blocked by`
- User said **Start AFK** (local)

**Read:** `work-to-pr-v2` only (it loads `issue-spec-review`, `tdd`, `pr-readiness-check`, AI PR review, merge gates).

**Do not** use `issue-processor` or run `/tdd` alone — always delegate the full `work-to-pr-v2` per-issue loop.

---

## Local entry

```bash
task-run-local.sh --agent agy [--epic N]
task-run-poll.sh --agent agy
task-run-local.sh --status
```

`task-run-server.sh` is a deprecated compatibility alias for `task-run-local.sh`.

---

## Invocation

```text
/task-run <epic> --local
/task-run --ready --local
```

| Flag | Behavior |
|------|----------|
| `--local` | Sequential one-at-a-time; merge-before-done (required) |
| `--server` | Deprecated — treat as `--local` |
| `--continue` | State sync + resume after interruption |
| `--ready` | All runnable `ready-for-agent` issues |

---

## Role: orchestrator loop

```
loop:
  1. Fetch issues (epic children or --ready)
  2. State sync — afk-state-sync.sh --epic <N> or --issues <list> [--apply]
  3. Dependency graph from ## Blocked by (done = PR squash-merged)
  4. Queue = unblocked + ready-for-agent
  5. Take exactly ONE issue (never parallel)
  6. Spawn subagent with work-to-pr-v2 per-issue loop (full path including safe merge)
  7. On success (merged + done + dev refreshed) → next unblocked issue
  8. On unsafe merge or failure → STOP queue (do not continue)
  9. needs-info → skip that issue, continue queue only if no hard failure
  10. Until queue empty or stopped
```

**Token scripts (orchestrator runs, do not re-implement in context):** `afk-state-sync.sh`, `issue-spec-check.sh`, `issue-context-pack.sh` — see `work-to-pr-v2` per-issue loop. Merge policy helpers: `scripts/lib/task-run-merge.sh`.

**Observe:** `task-run-local.sh` starts a run via `observe-event.sh run-start` and ends on tmux exit. Each subagent must follow work-to-pr-v2 step `observe-event.sh emit` protocol.

### Per-issue delegation (mandatory)

Delegate the **complete bounded** `work-to-pr-v2` per-issue loop to Gemini / Antigravity (`agy`) (fresh subagent). Orchestrator does **not** implement. Preserve: **max-concurrency=1**, dependency order, independent compact review, targeted tests, cumulative verification, fail-closed stops.

**Context pack** (reusable; prefer `issue-context-pack.sh` output + this shell):

| Field | Required |
|-------|----------|
| Objective | yes |
| Acceptance criteria | yes |
| Target / bounded files | yes |
| Constraints | yes |
| Verification commands | yes |

```text
Load and follow $AI_DEV_OS_HOME/skills/work-to-pr-v2/SKILL.md
Execute the "Per-issue loop" for issue #<N> only.
Working directory: <repo root>
Context pack: <objective, AC, bounded files, constraints, verify cmds>
Pass --lean if epic children have AFK preflight stamps.
Sequential only — do not use worktrees for parallelism.
After PR: wait for required checks, verify conflict-free, AI review SAFE only
(fail-closed: NONE/SKIPPED/UNKNOWN/BLOCKING stop; reuse persisted compact verdict),
squash-merge into dev, mark done only
after merge, refresh local dev from origin/dev.
On unsafe merge or failure: stop (do not process further issues in this subagent).
Do not process other issues. Do not ask questions. Never merge dev → main.
Return structured handoff only (see Evidence).
```

Subagent runs the **full** pipeline: `issue-spec-check.sh` → semantic `issue-spec-review` (if needed) → `issue-context-pack.sh` → claim → branch → `/tdd` → `pr-readiness-check` → `gh pr create` → AI PR review → **safe squash-merge** → **`done` after merge** → refresh `dev`.

Orchestrator does **not** skip spec review, PR readiness, AI PR review, or merge gates.

### Evidence & token efficiency

- Full command/test output **may** land in files; orchestrator receives **exit status**, **pass/fail counts**, **failing test names**, and **log path** — not raw dumps.
- **Never** ingest raw ANSI/TUI transcripts into orchestrator context.
- Require a **structured handoff** per issue:

| Handoff field | Notes |
|---------------|--------|
| issue | `#N` |
| objective | one line |
| changed files | paths only |
| test results | exit + counts + failing names + log path |
| commit / PR | sha and/or URL |
| risks / unresolved | or `none` |
| usage metrics | **only if** reliable structured metrics are exposed; else omit |

- Prefer **one batch** PR/status query after a run (or after each sequential issue completes) over repeated polling.

---

## Issue state machine

```
ready-for-agent → in-progress → done
                      ↓
                  needs-info
```

| Label | Meaning |
|-------|---------|
| `done` | PR **squash-merged** into `dev` — unblocks dependents |
| `needs-info` | Spec gap — skip until fixed |

---

## Parallelism

**None.** Max concurrent tasks = **1**. Do not open parallel worktrees for AFK batch execution.

---

## Autonomous mode

- No user prompts
- Squash-merge issue PRs into `dev` only when merge gates pass
- No direct commits to `main`/`dev`
- No `dev` → `main` PRs or merges (maintainer releases manually)
- No `--execute` in planning chat — this skill is the only batch executor
- Stop queue on unsafe merge or unrecoverable failure

---

## Stop conditions

- No unblocked `ready-for-agent` issues remain
- Unsafe merge (conflict, failed/pending required checks, blocking AI review, wrong base)
- Critical unrecoverable failure

---

## Report

```text
Task run complete

Done (merged):           #<list>
Stopped unsafe:          #<list or reason>
needs-info:              #<list>
Blocked:                 #<list>
```

### Usage snapshot (after batch)

After the report, record the AFK milestone:

```bash
usage-feedback.sh snapshot --milestone afk-run \
  --prs <done_count> \
  --needs-info <needs_info_count> \
  --spec-retries <retry_count> \
  --queued <queued_at_start> \
  --partial-footers <N> \
  [--afk-stalled] [--crash] \
  --duration-sec <approx> \
  --skills "task-run"
```

Use `TASK_RUN_STALE_MINUTES` (default 45) to set `--afk-stalled` when logs show no activity. Present snapshot per `usage-report` skill.

SSOT: `$AI_DEV_OS_HOME/skills/task-run/SKILL.md`
