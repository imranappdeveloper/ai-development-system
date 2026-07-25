---
name: bg-implement
description: >
  Background task implementation manager — executes task/tickets sequentially in
  the background using a subagent (Gemini) or tmux (Grok/Gemini fallback), runs /implement,
  verifies error-safety, squash-merges PRs, and reports progress & decisions in the main chat.
  Shares mutual-exclusion lock with bg-implement-task via work/task-run/bg-processor.lock.
---

# Background Implement — Task Implementation in the Background

Processes GitHub issues/tickets in the background while updating the main chat and letting the human handle decision-making.

**Mutual exclusion:** Only one of `/bg-implement` or `/bg-implement-task` may run at a time. Both use the shared lock file below.

---

## Shared processor lock (required)

**Lock path** (relative to the AI task manager project root): `work/task-run/bg-processor.lock`

**JSON shape:**

```json
{
  "skill": "bg-implement",
  "started_at": "ISO-8601",
  "ticket_or_task": "identifier of what is being worked",
  "conversation_id": "optional — subagent conversation ID if running in Subagent Mode"
}
```

| Field | Required | Notes |
|-------|----------|--------|
| `skill` | yes | `"bg-implement"` or `"bg-implement-task"` |
| `started_at` | yes | ISO-8601 timestamp when lock was acquired |
| `ticket_or_task` | yes | Issue number(s), epic, `--ready`, or short queue summary |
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
     Show skill + ticket. Then either:
     - **Poll every 30 seconds** until the lock is gone, then write this skill’s lock and continue; or
     - Offer **A** Wait (poll 30s) / **B** Cancel (exit without writing a lock).
4. Never spawn the background executor while another non-stale lock is held.

### Lock-release (all exit paths)

Delete `work/task-run/bg-processor.lock` as the **last** step before the process ends:

| Path | Who deletes |
|------|-------------|
| Queue empty / success | Background executor (last step after final ticket) |
| Hard failure / stop after failed ticket | Background executor before exit |
| User **Cancel** (orchestrator) | Orchestrator (and/or signal executor) — delete lock before exit |
| User **Complete** then finish current ticket | Executor after finishing that ticket, then delete lock |
| Orchestrator never spawned (user chose Cancel on wait) | No lock written — nothing to delete |

If the orchestrator holds the lock and the executor dies without cleanup, the next start’s **stale** rule (4h) recovers; prefer explicit delete on every known exit.

---

## 1. Orchestrator Mode (Main Chat Agent)

When the user invokes `/bg-implement` with a list of tickets, an epic, or `--ready` in the chat:

1. **Verify Project Bindings**: Ensure a valid client/project binding is present in `.ai-task-manager` or `ai-dev-os.yaml`.
2. **List and Confirm**: Summarize the tickets to be executed, and ask the user to confirm.
3. **Acquire shared lock** — follow [Shared processor lock](#shared-processor-lock-required) (check / wait-or-cancel / write lock). Do **not** spawn until the lock is held by this run.
4. **Choose Runtime**:
   - **Gemini/Antigravity (Subagent Mode)**: Spawn a background subagent (using `invoke_subagent` tool with `self` and `enable_write_tools=true`). Optionally update the lock’s `conversation_id` after spawn.
   - **Grok / CLI fallback (Tmux Mode)**: Propose to run `bg-implement.sh --agent <grok|agy> ...` in tmux in the background.
5. **Monitor and Report**:
   - In Subagent Mode: Listen for progress events and messages from the subagent. Print concise status updates in the chat.
   - In Tmux Mode: Set a timer/schedule to check status via `bg-implement --status` or tail `work/telemetry/events.jsonl` and the agent's log.
6. **Relay Decisions**: If the background agent gets stuck or needs clarification:
   - Pause the execution queue.
   - Print the problem and options (A/B/C) to the user in the main chat.
   - Send the user's decision back to the background agent.
7. **Graceful Interruption**: If the user requests to stop the process in between:
   - Prompt the user to choose:
     - **Complete**: Finish the currently running ticket, perform PR merge/resolution, then terminate the queue.
     - **Cancel**: Abort the active ticket, reset its status to `ready` on GitHub, delete local/remote branches created for it, and terminate.
   - On **Cancel** (and after **Complete** finishes): **delete** `work/task-run/bg-processor.lock` before exiting.

---

## 2. Background Executor Mode (The Background Runner)

The background runner (subagent or tmux agent) executes the following sequential loop:

```text
loop:
  1. Fetch issues list and sort by dependencies.
  2. Select next unblocked issue.
  3. Claim: mark issue as 'in-progress' on GitHub.
  4. Checkout branch: create issue/<N>-<short-slug> from 'dev'.
  5. Implement: run `/implement` (or its Matt Pocock engineering logic) to apply the ticket description.
  6. Verification & Error Safety check:
     - Run typechecking/compilation.
     - Run unit/integration tests.
     - Review diff to ensure NO new errors are introduced, error handling is proper, and current functionality is intact.
  7. If verification fails:
     - Attempt auto-fix (max 2 retries).
     - If still failing, comment on the issue and message the Orchestrator with the logs, pausing for a user decision.
  8. PR: push branch, create PR into 'dev'.
  9. Run PR readiness check & compact review. Verdict must be SAFE.
  10. AI PR Review: Post reviews, verify SAFE verdict.
  11. Squash-merge PR safely, delete remote branch, and mark issue 'done'.
  12. Refresh local dev branch from origin/dev.
  13. Repeat until queue empty.
  14. ALWAYS (success or failure exit): delete work/task-run/bg-processor.lock last.
```

### Detailed Steps

### Step 5 & 6 — Implement & Verification (Error-Safe Gate)
The background agent must be **error-safe**:
- Execute `/implement` skill on the ticket.
- Verify code compilation and run target test files.
- Inspect error boundaries: verify that any API additions or logic paths have appropriate `try-catch` structures or error propagation to prevent future crashes.
- Do NOT drive-by refactor or restructure adjacent folders.

### Step 7 — Handling Failures, Decisions, & Interruptions
If any step fails (e.g., tests still failing after 2 retries, git merge conflict, or ambiguous spec requirements):
- Do NOT proceed or silently fail-closed.
- Post a comment on the issue/PR detailing the failure.
- Notify the parent Orchestrator in the chat:
  - Subagent: `send_message` with detailed query and choice options.
  - Tmux: write failure details to `work/task-run/bg-implement-decision.json` and pause the run loop.
- Resume execution ONLY after receiving user approval / decision choice.

If a stop/cancel signal is received:
- Stop queue execution.
- If **Complete** is selected: finish current ticket (compile, test, PR, merge), then exit.
- If **Cancel** is selected: abort ticket, discard changes, delete local/remote branch, reset GitHub ticket status to `ready`, and exit.
- **Always** delete `work/task-run/bg-processor.lock` as the last step before the executor exits (success, failure, Complete, or Cancel).

### Step 11 & 12 — Merge & Refresh
- Target `dev` only. Never merge `dev` -> `main`.
- Merge using `gh pr merge --squash --delete-branch`.
- Refresh local dev using:
  ```bash
  git checkout dev && git pull --ff-only origin dev
  ```

---

## 3. Telemetry and Teleporting
- The runner must emit progress events via `observe-event.sh` for every step:
  - `bg-implement/start`, `bg-implement/implement`, `bg-implement/verify`, `bg-implement/pr-create`, `bg-implement/merge`, `bg-implement/end`.
- All outputs are logged to `work/task-run/bg-implement-<slug>-<agent>.log`.
- Prefer emitting `bg-implement/end` immediately before lock release.

SSOT: `$AI_DEV_OS_HOME/skills/bg-implement/SKILL.md`
