---
name: bg-implement-task
description: >
  Background processor for AI task manager tasks at process step Ready — lists and
  confirms Ready tasks, implements them sequentially against each task's linked
  project local_repo_path, advances Ready → In Progress → Test, and reports to the
  main chat. Shares mutual-exclusion lock with bg-implement via
  work/task-run/bg-processor.lock.
---

# Background Implement Task — Ready Tasks in the Background

Processes **AI task manager** tasks (not GitHub issues) that are at process step
`Ready`, while updating the main chat and letting the human handle decision-making.

**Mutual exclusion:** Only one of `/bg-implement` or `/bg-implement-task` may run at a time. Both use the shared lock file below.

> **Note:** Full executor depth (scripts, Supabase edge cases, tmux CLI) may expand in issue #102. This skill is a valid scaffold: structure matches `bg-implement`, and the **shared lock protocol is complete and required from the first release**.

---

## Shared processor lock (required)

**Lock path** (relative to the AI task manager project root): `work/task-run/bg-processor.lock`

**JSON shape:**

```json
{
  "skill": "bg-implement-task",
  "started_at": "ISO-8601",
  "ticket_or_task": "identifier of what is being worked",
  "conversation_id": "optional — subagent conversation ID if running in Subagent Mode"
}
```

| Field | Required | Notes |
|-------|----------|--------|
| `skill` | yes | `"bg-implement"` or `"bg-implement-task"` |
| `started_at` | yes | ISO-8601 timestamp when lock was acquired |
| `ticket_or_task` | yes | Task id(s), title summary, or queue summary |
| `conversation_id` | no | Subagent conversation id when known |

**Rules:**

- Plain JSON file only — **no** `flock` / OS-level file locks.
- **No** persistent wait queue across sessions; if the user cancels wait, they re-invoke the skill later.
- Stale threshold: **4 hours** from `started_at` (or file mtime if `started_at` missing/unparseable).

### Lock-acquire (orchestrator — before spawn)

Run **before** spawning any subagent or starting tmux:

1. Ensure `work/task-run/` exists (create if missing).
2. If `work/task-run/bg-processor.lock` **does not exist** → write the lock immediately, then continue to spawn.
3. If the lock **exists**:
   - Read JSON; print which `skill` is active and `ticket_or_task`.
   - If lock is **stale** (age > 4 hours) **and** no known active conversation/process for that lock → delete it, **warn** the user (`Stale bg-processor.lock cleared (age > 4h)`), then write a new lock and continue.
   - If lock is **not stale** → tell the user:  
     `Another processor is active — waiting until it completes.`  
     Show skill + ticket/task. Then either:
     - **Poll every 30 seconds** until the lock is gone, then write this skill’s lock and continue; or
     - Offer **A** Wait (poll 30s) / **B** Cancel (exit without writing a lock).
4. Never spawn the background executor while another non-stale lock is held.

### Lock-release (all exit paths)

Delete `work/task-run/bg-processor.lock` as the **last** step before the process ends:

| Path | Who deletes |
|------|-------------|
| Queue empty / success | Background executor (last step after final task) |
| Hard failure / stop after failed task | Background executor before exit |
| User **Cancel** (orchestrator) | Orchestrator (and/or signal executor) — delete lock before exit |
| User **Complete** then finish current task | Executor after finishing that task, then delete lock |
| Orchestrator never spawned (user chose Cancel on wait) | No lock written — nothing to delete |

If the orchestrator holds the lock and the executor dies without cleanup, the next start’s **stale** rule (4h) recovers; prefer explicit delete on every known exit.

---

## 1. Orchestrator Mode (Main Chat Agent)

When the user invokes `/bg-implement-task` (optionally with filters) in the chat:

1. **Verify Project Binding**: Ensure tasks’ linked Project has `local_repo_path` set (via task manager / Supabase / project binding). If missing for a selected task, report and halt for that task.
2. **List and Confirm**: Query tasks at process step `Ready`, summarize them, ask the user to confirm.
3. **Acquire shared lock** — follow [Shared processor lock](#shared-processor-lock-required) (check / wait-or-cancel / write lock). Do **not** spawn until the lock is held by this run.
4. **Choose Runtime**:
   - **Gemini/Antigravity (Subagent Mode)**: Spawn a background subagent. Optionally update the lock’s `conversation_id` after spawn.
   - **Grok / CLI fallback (Tmux Mode)**: Propose a background tmux run (scripting may land with #102).
5. **Monitor and Report**: Relay progress and surface decisions in the main chat (same pattern as `bg-implement`).
6. **Relay Decisions**: On stuck/ambiguous work, pause, present A/B/C options, resume only after user reply.
7. **Graceful Interruption**:
   - **Complete**: Finish the currently running task (implement + verify + set process step to `Test`), then terminate.
   - **Cancel**: Abort the active task, leave or restore process step appropriately (do not leave a half-claimed task as silently done), terminate.
   - On **Cancel** (and after **Complete** finishes): **delete** `work/task-run/bg-processor.lock` before exiting.

---

## 2. Background Executor Mode (The Background Runner)

High-level loop (detail may expand in #102):

```text
loop:
  1. Query AI task manager for tasks at process_step = 'Ready' (ordered by position).
  2. Select next task.
  3. Claim: update process_step to 'In Progress' (e.g. scripts/add-task.sh or equivalent).
  4. cd into the task's project local_repo_path.
  5. Implement: run /implement using task title, description, checklist, attachments as context.
  6. Verification: compile/type-check (and relevant tests). Retry ×2 on failure, then pause + notify orchestrator.
  7. On success: update process_step to 'Test'.
  8. Repeat until queue empty.
  9. ALWAYS (success or failure exit): delete work/task-run/bg-processor.lock last.
```

### Notes

- Changing `task_type` to `AFK` is **not** required — operate on any `Ready` task.
- Failures are surfaced to the orchestrator; never silently dropped.
- Do not drive-by refactor unrelated code in the linked project repo.

### Interruptions

If a stop/cancel signal is received:
- **Complete**: finish current task transition to `Test` when verification passes, then exit.
- **Cancel**: stop work; do not mark `Test` on incomplete work; exit.
- **Always** delete `work/task-run/bg-processor.lock` as the last step before the executor exits.

---

## 3. Telemetry

Emit progress events via `observe-event.sh` when available:

- `bg-implement-task/start`
- `bg-implement-task/implement`
- `bg-implement-task/verify`
- `bg-implement-task/test`
- `bg-implement-task/end`

Prefer emitting `bg-implement-task/end` immediately before lock release.

Logs (convention): `work/task-run/bg-implement-task-<slug>-<agent>.log`.

SSOT: `$AI_DEV_OS_HOME/skills/bg-implement-task/SKILL.md`
