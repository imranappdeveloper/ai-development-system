---
name: plan-task
description: Intelligent task planning skill that gathers context from the current project, decomposes a user's goal into structured 15-60 minute tasks with checklists and descriptions, previews the plan, and creates all tasks on confirmation. Use when the user wants to plan work, break down a feature, or says "plan task", "create tasks for", or "plan-task".
---

<what-to-do>

Structured planner for AI Task Manager. Decompose a goal into atomic tasks, preview, then create via `add-task` only after confirmation. Field contract matches `scripts/add-task.sh` / the Task model.

## Step 0 — Repository binding preflight (required)

A **repository planning binding** is required before previewing a plan that will create Tasks, and before any `add-task` create. Binding is the Client-qualified default Project pair in the source repository’s `.ai-task-manager`:

```ini
DEFAULT_CLIENT=ClientName
DEFAULT_PROJECT=ProjectName
```

Both must be present and resolve to the **same** qualified Project. `DEFAULT_EPIC` is optional and not part of the binding. The `add-task` CLI also enforces binding on create.

### Check

```bash
setup-repo-binding --check
# or: ~/.local/bin/setup-repo-binding --check
```

| Result | Action |
|--------|--------|
| **Exit 0 (valid binding)** | Continue the planning flow. Add **no extra question or confirmation** about binding. |
| **Missing/invalid + interactive** | Setup (below), **preserve the original user request / parsed goal**, then resume planning automatically. |
| **Missing/invalid + non-interactive** | **Stop** before plan preview or Task create. Do not prompt, infer, or create hierarchy. Exact remediation below. |
| **User cancels setup** | Create **nothing**. Preserve the original goal for a later retry. |

### Interactive missing/invalid binding

1. Briefly explain that this repository needs a Client → Project binding before planning Tasks.
2. **Preserve** the original user request and parsed goal (and any clarifications already gathered). Do not ask the user to restate the goal after setup.
3. Invoke:
   ```bash
   setup-repo-binding
   ```
   Uses the Task Manager contract (`list-clients`, `list-projects`, `add-client`, `add-project` as needed) and writes `.ai-task-manager`.
4. On **success**, **resume** the original planning request automatically from Step 1 (context → decompose → preview → confirm → create).
5. On **failure or cancellation**, stop with no Tasks created.

```bash
list-clients
list-projects [--client "Client"]
add-client --name "Name" [--create]
add-project --name "Name" --client "Client" [--create]
setup-repo-binding
setup-repo-binding --check
```

### Non-interactive missing/invalid binding

Stop safely; never prompt, infer, or create hierarchy:

```text
Repository planning binding required (DEFAULT_CLIENT + DEFAULT_PROJECT in .ai-task-manager).
Run interactively in the source repository:

  setup-repo-binding

Then retry the original plan-task request. Non-interactive runs never prompt, infer, or create hierarchy.
```

**Never create a throwaway task** (or any Task) solely to resolve binding or hierarchy.

---

## Step 1 — Gather Project Context

Read silently (do not narrate each read):

1. `CONTEXT.md` (if present) — domain model and glossary
2. `README.md` (if present) — project overview
3. `git log --oneline -10` — recent work
4. `git diff --stat HEAD` — current changes
5. `.ai-task-manager` hierarchy defaults (binding required; epic optional):
   - `DEFAULT_CLIENT=Name` — required binding
   - `DEFAULT_PROJECT=Name` — required binding (Project under a Client)
   - `DEFAULT_EPIC=Name` — optional Epic under a Project
   - Prefer explicit `DEFAULT_CLIENT` + `DEFAULT_PROJECT`; repair via `setup-repo-binding` when invalid

Use domain language, active work, and stack from this context.

---

## Step 2 — Understand the Goal

The user message is the goal. Clarify only if genuinely ambiguous and unresolvable from context — one question max. Otherwise proceed.

If binding setup already ran in Step 0, reuse the **preserved original goal** — do not re-ask.

---

## Step 3 — Decompose into Tasks

### Size

- Each task: **15–60 minutes** focused work
- Over 60 → split; under 15 → merge with a related task

### User-settable fields (per task)

Same contract as `add-task`. Never set system-managed fields (`id`, `position`, timestamps, attachments, document linkage, raw foreign keys).

| Field | Guidance |
|-------|----------|
| **Title** | Action verb phrase, specific and scannable |
| **Priority** | `High` / `Medium` / `Low` (default Medium if unset) |
| **Estimate** | Integer minutes **15–60**. Positive whole minutes only. |
| **Status** | Default **`To Do`**. Honor an explicitly requested **valid** status: `To Do`, `Plan`, `Working`, `Blocker`, `Done`. |
| **Description** | Structured body (see format below) |
| **Due date** | Optional `YYYY-MM-DD` — only if explicitly assigned to **that** generated task |
| **Due time** | Optional `HH:MM` — only if explicitly assigned to **that** generated task |
| **Client / Project / Epic** | Shared hierarchy for the plan (binding defaults; see Step 5) |

### Status and Estimate (critical)

- **Estimate never implies workflow status `Plan`.** App “Planned” means estimate is set; status is independent.
- Default every generated task to `--status "To Do"` unless the user explicitly asked for another valid status for the plan or a specific task.
- Do not switch status to `Plan` merely because an estimate is present.

### Due date / time (critical)

- Leave due date and due time **unset** unless the user explicitly assigns them to a **generated task**.
- An overall goal deadline does **not** propagate automatically to every task.
- If the user assigns dates/times to specific tasks only, set those tasks only.

### Description format

App parses checklist items from description. Use this shape:

```
[1-3 sentence high-level summary. Non-technical. What & why only.]

**Prompt:**
• Technical point 1 — reference actual files, functions, or domain terms from context
• Technical point 2 — describe exact behaviour or outcome expected
• Technical point 3 — include edge cases, constraints, or acceptance criteria

- [ ] Checklist step 1
- [ ] Checklist step 2
- [ ] Checklist step 3
```

Rules:

- Opening summary: plain English — no code paths or jargon
- `**Prompt:**` block: specific, for AI agents, grounded in context
- Checklist (`- [ ]`): 3–7 concrete steps, last, after a blank line

---

## Step 4 — Show the Plan

Binding must already be valid (Step 0). Preview uses bound Client/Project (or explicit overrides).

```
## 📋 Plan: [Goal Summary]
**Client:** [Client Name or —]
**Project:** [Project Name or Unassigned]
**Epic:** [Epic Name or —]
**Total Tasks:** N  |  **Total Estimate:** X min

---

### Task 1 — [Title]
- **Priority:** High/Medium/Low
- **Estimate:** X min
- **Status:** To Do
- **Description:** [1-3 sentence plain summary]
- **Prompt:**
  • Technical point 1
  • Technical point 2
- **Checklist:**
  - [ ] Step 1
  - [ ] Step 2
  - [ ] Step 3

---

### Task 2 — [Title]
...
```

**Due date / due time in preview:** include `- **Due date:** YYYY-MM-DD` and/or `- **Due time:** HH:MM` **only when set for that task**. Omit those lines entirely when unset.

Then ask:

> **Does this plan look right? Reply `yes` to create all tasks, or tell me what to change.**

Never skip the preview. Wait for confirmation.

---

## Step 5 — On Confirmation

When the user says `yes` (or equivalent):

### Hierarchy (optional beyond binding; preserve ancestry validation)

1. Prefer names from the user request, then `.ai-task-manager` defaults (`DEFAULT_CLIENT`, `DEFAULT_PROJECT`, `DEFAULT_EPIC`). Binding already validated in Step 0.
2. Include enough ancestor flags when Project/Epic names may collide (`--client`, `--project`).
3. If an Epic must exist first:
   ```bash
   ~/.local/bin/add-epic --name "Epic" --project "Project" [--client "Client"] --create
   ```
4. Non-interactive: never invent hierarchy; omit flags rather than guessing. Missing/ambiguous/inconsistent names fail safely via the CLI (fail closed).
5. **Never create a throwaway task** solely to resolve hierarchy or trigger pickers. Resolve with binding, explicit flags, `add-epic`, or one clarifying question. When creating the **real** planned tasks interactively, the CLI may offer pickers if hierarchy is still incomplete — capture printed Client/Project/Epic from that real create and reuse names for the remaining real tasks.

### Create each task

CLI: `~/.local/bin/add-task` (or `add-task` on `PATH`). Include only hierarchy and schedule flags that apply. `add-task` re-checks binding; with a valid binding this is a fast path with no extra user confirmation.

```bash
add-task \
  --title "Task title here" \
  --description "High-level summary sentence.\n\n**Prompt:**\n• Technical point 1\n• Technical point 2\n\n- [ ] Step 1\n- [ ] Step 2\n- [ ] Step 3" \
  --client "ClientName" \
  --project "ProjectName" \
  --epic "EpicName" \
  --priority High \
  --estimate 30 \
  --status "To Do"
```

- Pass `--status` as resolved above (default `To Do`; honor explicit valid override).
- Pass `--due-date` / `--due-time` **only when present** on that task.
- Omit unset optional flags entirely.
- Never pass system-managed fields.

### Done summary

```
✅ Created N tasks for [Goal Summary]
  → [Task 1 title] (ID: ...)
  → [Task 2 title] (ID: ...)
```

Never log or echo Supabase credentials, API keys, or Authorization headers.

---

## Rules

- **Binding first:** validate `DEFAULT_CLIENT` + `DEFAULT_PROJECT` before plan preview that will create Tasks; interactive setup then resume original request; non-interactive stop with `setup-repo-binding` remediation
- Estimate 15–60 minutes per planned task; CLI requires positive whole minutes when estimate is set
- Estimate does not set status `Plan`; status defaults to `To Do` unless explicitly overridden with a valid status
- Due date/time only when explicitly assigned per task; goal-level deadlines do not auto-apply
- Preview and create commands show/pass due fields only when set
- Always preview; wait for confirmation before any `add-task`
- No throwaway tasks for hierarchy resolution or binding probes
- Use domain terms from CONTEXT.md (Client, Project, Epic, Task); no legacy “project” meaning Client
- If no CONTEXT.md, infer language from README and code structure
- Keep description language precise — avoid vague verbs without specifics

</what-to-do>
