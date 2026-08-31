---
name: bg-implement-task
description: >
  Background processor for AI task manager tasks at process step Ready and type AFK — lists and
  confirms Ready AFK tasks, implements them sequentially against each task's linked
  project local_repo_path, advances Ready → In Progress → Test, and reports to the
  main chat. Shares mutual-exclusion lock with bg-implement via
  work/task-run/bg-processor.lock.
---

# Background Implement Task — Ready Tasks in the Background

Processes **AI task manager** tasks (not GitHub issues) that are at process step
`Ready` and have `task_type = AFK`, while updating the main chat and letting the human handle decision-making.

**Mutual exclusion:** Only one of `/bg-implement` or `/bg-implement-task` may run at a time. Both use the shared lock file below.

**Scope:** Only tasks at process step `Ready` that have `task_type = AFK`. Do **not** process HITL tasks.

**Task-manager root:** The AI Task Manager project that owns the scripts and lock directory (typically `/Users/<you>/Documents/projects/ai-task-manager` or the bound clone). Resolve it from the session binding / `.ai-task-manager` / user workspace — never hardcode machine paths in committed artifacts.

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

1. Ensure `work/task-run/` exists under the **task-manager project root** (create if missing).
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

## 0. Task Manager CLI & data contracts

Credentials: `SUPABASE_URL` + `SUPABASE_ANON_KEY` from env or `~/.config/ai-task-manager/config`. Scripts never print secrets.

Local defaults (cwd = task-manager root or bound repo with `.ai-task-manager`):

- `DEFAULT_CLIENT`, `DEFAULT_PROJECT` (required for list/create under a project)
- Optional `DEFAULT_EPIC`

### 0.1 List tasks — `scripts/list-tasks.sh` (read-only)

**Location:** `<task-manager-root>/scripts/list-tasks.sh`

**Real flags (current):**

| Flag | Required | Behavior |
|------|----------|----------|
| `--project "Name"` | yes\* | Project that owns tasks (\*or `DEFAULT_PROJECT`) |
| `--client "Name"` | no | Qualify project when names collide |
| `--epic "Name"` | no | Limit to tasks under this epic |
| `--json` | no | Machine-readable JSON array |
| `-h` / `--help` | no | Usage |

**Not supported today:** `--process-step`, `--status` filter, `--id`, output of `process_step`, `position`, checklist fields, attachments, or `local_repo_path`.

Human output fields: title, task_id, description, **status**, estimate, due date/time, client/project/epic names+ids.

JSON object shape (per task):

```json
{
  "task_id": "uuid",
  "title": "...",
  "description": "...",
  "status": "To Do",
  "estimate_minutes": null,
  "due_date": null,
  "due_time": null,
  "client_id": "...",
  "client_name": "...",
  "project_id": "...",
  "project_name": "...",
  "epic_id": null,
  "epic_name": null
}
```

**Examples:**

```bash
cd <task-manager-root>
./scripts/list-tasks.sh --project "Mobile" --client "Acme"
./scripts/list-tasks.sh --project "Mobile" --epic "Auth" --json
```

### 0.2 Create tasks — `scripts/add-task.sh` (create only)

**Location:** `<task-manager-root>/scripts/add-task.sh`

**Real flags (current):** create-only intake. Requires `--title`. Optional: `--description`, `--client`, `--project`, `--epic`, `--priority`, `--status` (**create: `To Do` only**), `--estimate`, `--due-date`, `--due-time`, `--task-type HITL|AFK`.

New tasks always land at process step `To Do` (dual-write `status` + `process_step`).

**Not supported today:** `--id <task-id>`, `--process-step` update, PATCH/update mode.

### 0.3 Intended process-step update CLI (preferred when implemented)

Documented target interface for agents (aligns with issue #102). **As of this skill revision these flags are not implemented on `add-task.sh`** — use the Supabase REST path in §0.4 until scripts gain update mode.

```bash
# Claim
./scripts/add-task.sh --id <task-id> --process-step 'In Progress'
# Done implement+verify → hand off to human Test step
./scripts/add-task.sh --id <task-id> --process-step 'Test'
```

When implementing CLI update mode later: dual-write **`process_step` and `status`** to the same wire value (app convention after legacy contraction). Never invent intermediate steps; only set the step you mean.

### 0.4 Working path today — Supabase REST

Use the same credentials as the scripts. Prefer `jq` for safe JSON. **Never log** keys or full `Authorization` headers.

#### List Ready tasks (ordered by `position`)

```bash
# Filter server-side on process_step = Ready and task_type = AFK; order by position ascending.
# Optional: &project_id=eq.<uuid>
curl -sS -f \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  "${SUPABASE_URL}/rest/v1/tasks?select=id,title,description,status,process_step,position,priority,task_type,estimate_minutes,due_date,due_time,client_id,project_id,epic_id,is_blocked&process_step=eq.Ready&task_type=eq.AFK&order=position.asc"
```

Hybrid (when you only need project-scoped human listing first):

```bash
./scripts/list-tasks.sh --project "$PROJECT" --client "$CLIENT" --json
# Then re-fetch Ready rows via REST above (list-tasks does not return process_step).
```

#### Load one task + attachments

```bash
# Task
curl -sS -f \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  "${SUPABASE_URL}/rest/v1/tasks?id=eq.${TASK_ID}&select=*"

# Attachments (file_name, file_url)
curl -sS -f \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  "${SUPABASE_URL}/rest/v1/attachments?task_id=eq.${TASK_ID}&select=id,file_name,file_url,uploaded_at"
```

**Checklist:** not a separate table — markdown checkboxes live inside `description` (see app `MarkdownChecklistParser`: `- [ ]` / `- [x]` lines). Parse description for checklist items; treat them as implement acceptance bullets.

#### Project `local_repo_path`

```bash
curl -sS -f \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  "${SUPABASE_URL}/rest/v1/projects?id=eq.${PROJECT_ID}&select=id,name,client_id,local_repo_path"
```

#### Update process step (claim / complete)

Dual-write `process_step` + `status` (mirror):

```bash
# Ready → In Progress (claim)
curl -sS -f -X PATCH \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  -H "Content-Type: application/json" \
  -H "Prefer: return=representation" \
  -d '{"process_step":"In Progress","status":"In Progress"}' \
  "${SUPABASE_URL}/rest/v1/tasks?id=eq.${TASK_ID}"

# In Progress → Test (after implement + verify success)
# Always append test points + expected results to description and trigger hot reload
curl -sS -f -X PATCH \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  -H "Content-Type: application/json" \
  -H "Prefer: return=representation" \
  -d "{\"process_step\":\"Test\",\"status\":\"Test\",\"description\":\"${UPDATED_DESCRIPTION_WITH_TEST_POINTS}\"}" \
  "${SUPABASE_URL}/rest/v1/tasks?id=eq.${TASK_ID}"
```

Optional cancel restore (only if this run claimed the task and work is abandoned):

```bash
# In Progress → Ready (re-queue; do not invent other steps)
curl -sS -f -X PATCH \
  -H "apikey: ${SUPABASE_ANON_KEY}" \
  -H "Authorization: Bearer ${SUPABASE_ANON_KEY}" \
  -H "Content-Type: application/json" \
  -H "Prefer: return=representation" \
  -d '{"process_step":"Ready","status":"Ready"}' \
  "${SUPABASE_URL}/rest/v1/tasks?id=eq.${TASK_ID}"
```

### 0.5 Script gaps (honest)

| Need | `list-tasks.sh` | `add-task.sh` | Working alternative |
|------|-----------------|---------------|---------------------|
| Filter Ready | ❌ no `--process-step` | n/a | REST `process_step=eq.Ready` |
| Return `process_step` / `position` | ❌ | n/a | REST select |
| Return attachments | ❌ | n/a | REST `attachments` |
| Project `local_repo_path` | ❌ (list-projects also omits) | n/a | REST `projects?select=...,local_repo_path` |
| Update process step | n/a | ❌ no `--id` / update | REST PATCH dual-write |

Prefer implementing CLI update later as `add-task.sh --id … --process-step …` without changing create-intake safety (create still To Do only).

---

## 1. Orchestrator Mode (Main Chat Agent)

When the user invokes `/bg-implement-task` (optionally with filters: `--project`, `--client`, `--epic`, task ids) in the chat:

### Step 1 — Resolve task-manager root & credentials

1. Resolve **task-manager project root** (workspace or known clone that contains `scripts/list-tasks.sh`).
2. Ensure Supabase credentials are available (env or config file) without printing them.
3. Resolve default client/project from `.ai-task-manager` when flags omitted.

### Step 2 — List Ready tasks

1. Query tasks that are at process step `Ready` and have `task_type = AFK` via **§0.4 REST** (ordered by `position`), optionally narrowed by project/epic from flags or defaults.
2. Optionally cross-check with `list-tasks.sh --json` for human project scoping (knowing it is not Ready/AFK-filtered).
3. If queue empty → tell the user `(no Ready AFK tasks)` and **exit without writing a lock**.

### Step 3 — Verify project binding (`local_repo_path`)

For each candidate task:

1. Resolve `project_id` (task field).
2. Fetch Project `local_repo_path` (§0.4).
3. Rules:
   - Missing `project_id` → **halt that task**: report `Task <id> has no linked Project — cannot implement`.
   - Null/empty `local_repo_path` → **halt that task**: report  
     `Project <name> (<id>) has no local_repo_path — set it in AI Task Manager before background implement.`
   - Path set but directory does not exist on this machine → **halt that task**: report path missing on disk.
4. Tasks that fail binding are **excluded** from the confirmed queue (or block the whole run if user asked for a specific id). Never silently skip — always print the reason.

### Step 4 — List and proceed

Display the executable queue for the user with task title and task ID:

```text
Ready queue (N):
  1. <title>  id=<uuid>  project=<name>  path=<local_repo_path>
  2. ...
```

If tasks are verified in the task manager, display task title and id found and proceed automatically with implementation.
Do **not** acquire lock or spawn until queue is verified.

### Step 5 — Acquire shared lock

Follow [Shared processor lock](#shared-processor-lock-required).  
`ticket_or_task` example: `"ready-queue:3 tasks"` or first task id + count.

Do **not** spawn until this skill holds the lock.

### Step 6 — Choose runtime

- **Gemini/Antigravity (Subagent Mode):** Spawn a background subagent (`invoke_subagent` / equivalent with write tools). Optionally update the lock’s `conversation_id` after spawn.
- **Gemini / CLI fallback (Tmux Mode):** Propose a dedicated tmux session running this skill’s executor prompt (there is no required `bg-implement-task.sh` yet — agent-driven loop is valid). Session name convention: `bg-implement-task`. Logs under `work/task-run/`.

### Step 7 — Monitor and report

- Subagent: listen for progress messages; print concise status in main chat.
- Tmux: poll log / `work/telemetry/events.jsonl` / decision file.
- Surface every failure; **never silent-drop** a task.

### Step 8 — Relay decisions

If the background agent is stuck (verify failed ×2, ambiguous spec, missing binding mid-run):

1. Pause the queue.
2. Print problem + **A/B/C** options in main chat.
3. Forward the user’s choice to the executor.
4. Resume only after a decision.

Decision file convention (tmux): `work/task-run/bg-implement-task-decision.json`

### Step 9 — Graceful interruption

If the user requests stop mid-run:

| Choice | Behavior |
|--------|----------|
| **Complete** | Finish current task (implement + verify + set process step to `Test` if verify passes), then stop queue |
| **Cancel** | Abort current task work; if this run claimed it (`In Progress`), restore `Ready` unless the user orders otherwise; do **not** set `Test` on incomplete work; stop queue |

On **Cancel** (and after **Complete** finishes): **delete** `work/task-run/bg-processor.lock` before exiting.

---

## 2. Background Executor Mode (The Background Runner)

The background runner (subagent or tmux agent) executes the following sequential loop. It runs **inside the task-manager context for status APIs** and **uses isolated Git Worktrees under `local_repo_path` for implementation**.

```text
loop:
  1. Query AI task manager for tasks at process_step = 'Ready' and task_type = 'AFK' (ordered by position).
     Apply optional project/epic filters from orchestrator handoff.
  2. Select next task (skip is_blocked=true unless orchestrator overrode).
  3. Load full context: title, description (incl. markdown checklist), attachments,
     project local_repo_path.
  4. Binding gate: if local_repo_path missing or not a directory → report, do not claim,
     notify orchestrator; continue or halt per policy.
  5. Claim: update process_step + status to 'In Progress' (REST or intended add-task CLI).
     Emit telemetry bg-implement-task/implement start context after claim.
  6. Worktree setup:
       - Ensure `dev` branch exists in `local_repo_path`: `git show-ref --verify --quiet refs/heads/dev || git branch dev` (auto-create from default branch if missing).
       - Create worktree branch from `dev`: `git worktree add work/worktrees/bg-task-<task_id> -b bg-task/<task_id> dev`
       - Symlink/copy build caches (.dart_tool/, pubspec.lock, node_modules/ if present) into the worktree path.
       - cd into the worktree directory.
  7. Implement: run /implement (or equivalent engineering implement skill) using:
       - title as objective
       - description + checklist items as requirements
       - attachment URLs/names as supporting context
     Stay scoped; no drive-by refactors outside the task.
  8. Verification (error-safe gate in worktree):
       - Run compile / type-check / static analysis for the stack (e.g. dart analyze / flutter test / npm test).
       - Prefer targeted tests when the task names them.
       - On failure: auto-retry fix up to 2 times total retries.
       - If still failing: pause, write failure details, notify orchestrator; do NOT advance to Test.
  9. On verify success (Merge & Cleanup):
       - cd back to project's main local_repo_path.
       - Checkout `dev` branch: `git checkout dev`.
       - If `dev` working tree has uncommitted edits: run `git stash`.
       - Merge: `git merge bg-task/<task_id>`.
       - If merge conflicts occur: inspect conflicted files, check & fix merge conflicts automatically using git/editor context, and commit merge. If unresolvable, pause and prompt orchestrator with options.
       - If stashed earlier: `git stash pop`.
       - Cleanup: remove worktree (`git worktree remove --force work/worktrees/bg-task-<task_id>`) and delete branch (`git branch -d bg-task/<task_id>`).
       - Add simple test points with expected result to the task description field.
       - Trigger hot reload (via `hot_reload` MCP tool or VM service signal if app is running).
       - Update process_step + status to 'Test' (dual-write).
       - Emit bg-implement-task/test.
 10. Repeat until queue empty or stop signal.
 11. ALWAYS (success or failure exit): emit bg-implement-task/end, then delete
     work/task-run/bg-processor.lock last.
```

### Detailed steps

#### Claim (Ready → In Progress)

- Only claim when about to start work (not before binding check).
- Prefer intended CLI when available; else REST PATCH (§0.4).
- If claim fails (network/RLS/constraint): **surface error**, do not pretend the task is in progress; notify orchestrator.

#### Worktree Isolation & Cache Symlinking

- Ensure `dev` branch exists in `local_repo_path` (`git show-ref --verify --quiet refs/heads/dev || git branch dev` to auto-create from default branch if missing).
- Create isolated worktree from `dev` branch under `work/worktrees/bg-task-<task_id>` inside `local_repo_path` (`git worktree add work/worktrees/bg-task-<task_id> -b bg-task/<task_id> dev`).
- Copy or symlink `.dart_tool/` (or stack equivalent) to avoid cache rebuilds and ensure instant static analysis (`dart analyze`).
- All code modifications, compilation checks, and unit tests execute inside this isolated worktree directory.

#### Implement

- Working directory = worktree path (`work/worktrees/bg-task-<task_id>`).
- Use task text as the requirement SSOT for this unit of work.
- Parse checklist from description; implement until checklist intent is met or document residual gaps in the failure/notify message.

#### Verification & retries

| Attempt | Action |
|---------|--------|
| 0 | Run compile/type-check (+ relevant tests) inside worktree |
| Fail | Fix → re-run (retry 1) |
| Fail | Fix → re-run (retry 2) |
| Still fail | Pause queue; notify orchestrator with logs/commands/errors; leave step at `In Progress` |

Never mark `Test` after failed verification.

#### Merge & Worktree Cleanup

- Switch back to `local_repo_path` and checkout `dev` branch (`git checkout dev`).
- Stash `dev` uncommitted changes if dirty (`git stash`).
- Execute `git merge bg-task/<task_id>`.
- **Merge conflict resolution:** On conflict, read conflict markers, auto-resolve differences using code context, run `git add .` and `git commit`, then verify.
- Pop stash if used (`git stash pop`).
- Clean up worktree: `git worktree remove --force work/worktrees/bg-task-<task_id>` and delete branch `git branch -D bg-task/<task_id>`.

#### Advance to Test

- Dual-write `process_step` + `status` = `Test`.
- **Mandatory test points:** Always append simple test points with expected results to the task `description` field when advancing to `Test`.
- **Mandatory hot reload:** Always execute hot reload (via `hot_reload` MCP tool or VM service signal) to show changes live if the application is running.
- Log success with task id + title.
- Do **not** auto-advance past Test (Log / Feedback / Complete are human or other workflows).

#### Failures & decisions

If any step fails hard (claim error, missing path after claim, verify ×2, ambiguous requirements):

- Do **not** proceed or silently fail-closed.
- Notify orchestrator:
  - Subagent: message with options.
  - Tmux: write `work/task-run/bg-implement-task-decision.json` and pause.
- Resume only after user decision.

#### Interruptions

| Signal | Behavior |
|--------|----------|
| **Complete** | Finish current task through Test if verification passes; then exit |
| **Cancel** | Stop work; restore `Ready` if this run left the task `In Progress` incomplete; exit |
| Any exit | Delete `work/task-run/bg-processor.lock` last |

---

## 3. Telemetry

Emit progress events via `$AI_DEV_OS_HOME/scripts/observe-event.sh` when available. Prefer structured `emit` with skill name `bg-implement-task`.

### Logical event names (skill contract)

| Event | When |
|-------|------|
| `bg-implement-task/start` | Executor begins (after lock held) |
| `bg-implement-task/implement` | Claimed task; implementation work starts/ends |
| `bg-implement-task/verify` | Compile/type-check/tests start/end (include retry index on failure) |
| `bg-implement-task/test` | Process step successfully advanced to `Test` |
| `bg-implement-task/end` | Executor finishing (success, empty queue, cancel, or hard stop) — **before** lock release |

### Example observe-event invocations

```bash
# Run envelope (optional but recommended)
"$AI_DEV_OS_HOME/scripts/observe-event.sh" run-start --skill bg-implement-task --agent agy

# Step-style emits (map logical names into --type step_start|step_end + --step)
"$AI_DEV_OS_HOME/scripts/observe-event.sh" emit --type step_start \
  --skill bg-implement-task --step implement --issue "" --status ok
"$AI_DEV_OS_HOME/scripts/observe-event.sh" emit --type step_end \
  --skill bg-implement-task --step verify --status fail

"$AI_DEV_OS_HOME/scripts/observe-event.sh" run-end --status ok
```

If `observe-event.sh` is missing, append a one-line JSON record to  
`work/task-run/bg-implement-task-events.jsonl` with at least:  
`{"event":"bg-implement-task/…","task_id":"…","ts":"ISO-8601","status":"ok|fail"}`  
so failures remain auditable. **Never** skip failure reporting solely because telemetry failed.

Prefer emitting `bg-implement-task/end` immediately before lock release.

**Logs (convention):**  
`work/task-run/bg-implement-task-<slug>-<agent>.log` under the task-manager root.

---

## 4. Non-goals

- Not a GitHub issue AFK runner (that is `/bg-implement` / `/task-run`).
- Does not merge PRs or mark GitHub issues done unless the **task description** itself requires work that includes those steps in the linked repo — default path is implement + verify + process step `Test` only.
- Does not process tasks of type `HITL`.
- Does not skip process steps (no Ready → Test without In Progress).
- Does not implement without user confirmation of the Ready queue (orchestrator).
- Never merge `dev` → `main` in any linked repo.

---

## 5. Quick reference

| Mode | Responsibility |
|------|----------------|
| Orchestrator | List Ready AFK tasks, bind-check `local_repo_path`, confirm, lock, spawn, relay decisions |
| Executor | Claim In Progress → implement in repo → verify (×2) → Test → next; lock release |
| Lock | `work/task-run/bg-processor.lock` shared with `/bg-implement` |
| Status API | REST dual-write today; intended `add-task.sh --id --process-step` later |
| Telemetry | `bg-implement-task/{start,implement,verify,test,end}` |

SSOT: `$AI_DEV_OS_HOME/skills/bg-implement-task/SKILL.md`
