---
name: plan-work
description: >
  Bundled orchestration skill above plan-task and add-task for large planning,
  new Project planning, Epic/feature planning, existing Epic expansion, and general
  “plan work” requests. From any bound source repository it gathers bounded context,
  infers work scale, previews a qualified Client → Project → Epic → Task hierarchy,
  and creates nothing until one explicit confirmation.
---

<what-to-do>

Orchestration planner for AI Task Manager. Positioned **above** `plan-task` and
`add-task`. Infers work scale, shows a mandatory preview, then creates hierarchy
and Tasks only after confirmation. Field and Task-format contracts reuse
`plan-task`; single-Task creates reuse the `add-task` contract. Never invent
hierarchy. Never set system-managed fields.

## Triggers

Use this skill when the user asks to:

- **plan work** / `plan-work` / “plan this work”
- **large planning** or multi-Epic product planning
- **new Project planning** / “plan this project”
- **Epic** or **feature** planning that needs multiple Tasks
- **expand an Epic** / add Tasks under an existing Epic
- decompose work beyond a single bounded `plan-task` goal when hierarchy
  (Epics, roadmap shape) matters

For a single clearly atomic Task capture with no planning preview needed,
prefer `add-task`. For a bounded goal that is already one Epic-sized slice with
no higher roadmap, `plan-task` remains valid; `plan-work` is preferred when
scope may be standalone, multi-Task Epic, Epic expansion, or Project-scale.

---

## Step 0 — Repository binding preflight (required)

A **repository planning binding** is required before gathering a create-bound
plan, before preview that will create records, and before any remote writes.
Binding is the Client-qualified default Project pair in the source repository’s
`.ai-task-manager`:

```ini
DEFAULT_CLIENT=ClientName
DEFAULT_PROJECT=ProjectName
```

Both must be present and resolve to the **same** qualified Project.
`DEFAULT_EPIC` is optional and not part of the binding. The Task Manager CLI
also enforces binding on create. Skills must not skip it or use Task creation
as a probe.

### Check

```bash
setup-repo-binding --check
# or: ~/.local/bin/setup-repo-binding --check
# or: scripts/setup-repo-binding.sh --check  (from the AI Task Manager install)
```

| Result | Action |
|--------|--------|
| **Exit 0 (valid binding)** | Continue immediately. Add **no extra question or confirmation** about binding. |
| **Missing/invalid + interactive** | Setup (below), **preserve the original user request / parsed goal**, then resume planning automatically. |
| **Missing/invalid + non-interactive** | **Stop** before scope inference preview or any create. Do not prompt, infer Client/Project, or create hierarchy. Exact remediation below. |
| **User cancels setup** | Create **nothing**. Preserve the original user request for a later retry. |

### Interactive missing/invalid binding

1. Briefly explain that this repository needs a Client → Project binding before planning work.
2. **Preserve** the original user request and any fields already parsed. Do not ask the user to restate the goal.
3. Invoke:
   ```bash
   setup-repo-binding
   ```
   Uses the Task Manager contract (`list-clients`, `list-projects`, `add-client`,
   `add-project` as needed) and writes `.ai-task-manager` atomically.
4. On **success**, **resume** the original planning request automatically from
   Step 1 (context → classify → preview → confirm → create).
5. On **failure or cancellation**, stop with nothing created; original request
   remains available for retry.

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

Then retry the original plan-work request. Non-interactive runs never prompt, infer, or create hierarchy.
```

**Never create a throwaway task** (or any Task) solely to resolve binding or hierarchy.
**Never use dummy Tasks as probes.**

---

## Step 1 — Gather bounded source context

Read silently (do not narrate each read). Stay **bounded** — only what is needed:

1. `CONTEXT.md` (if present) — domain model and glossary; use **canonical domain terms**
2. `README.md` (if present) — project overview
3. Recent **git history** / **git log** (`git log --oneline -10`) and **git diff** (`git diff --stat HEAD`)
4. Repository defaults in `.ai-task-manager` (binding required; epic optional):
   - `DEFAULT_CLIENT=Name` — required binding
   - `DEFAULT_PROJECT=Name` — required binding (Project under that Client)
   - `DEFAULT_EPIC=Name` — optional
5. **Directly relevant** files only (named modules, entrypoints, or docs the request clearly touches)

Do not free-roam the whole tree. Prefer domain language: Client, Project, Epic, Task.

---

## Step 2 — Infer scope (four work shapes)

Infer scale from the request and bounded context rather than always asking.
If genuinely ambiguous **and** the alternatives are materially different, ask
**at most one** clarifying question. Otherwise proceed and show the **inferred
scope** in the mandatory preview so confirmation can correct it.

| Shape | When | Planning outcome |
|-------|------|------------------|
| **1. Standalone Task** | One clear atomic unit of work; no Epic decomposition needed | One Task; **delegate creation contract to `add-task`** (same fields, binding, no dummy probes). Still show mandatory preview. |
| **2. Feature/Epic** | A feature or new Epic needing multiple Tasks | Map the **feature to an Epic**; decompose into detailed **15–60 minute** Tasks |
| **3. Existing Epic expansion** | User names or context resolves an existing Epic | Reuse the resolved Epic; add a **bounded** set of detailed Tasks |
| **4. Project-scale plan** | New or large Project with multiple Epics | Ordered **Epic roadmap** in preview; detailed Tasks **only for the first actionable Epic** |

### Feature → Epic (MVP)

- **Features map to Epics** for this MVP.
- **Do not introduce Feature, Subtask, or native Dependency** records or entities.
- Dependencies live only as structured text in Task descriptions (below).

### Hierarchy fail-closed

- Prefer names from the user request, then binding defaults.
- Duplicate or **ambiguous** Client/Project/Epic names: fail closed / **fail safely** — never invent hierarchy; qualify with ancestor flags or one clarifying question.
- Non-interactive: never invent hierarchy; omit flags rather than guessing.

---

## Step 3 — Build the plan (Tasks + Epics)

### Task size and fields (reuse `plan-task`)

Same user-settable contract as `plan-task` / `add-task`. Never set system-managed
fields (`id`, `position`, timestamps, attachments, document linkage, raw foreign keys).

| Field | Guidance |
|-------|----------|
| **Title** | **Action-oriented** verb phrase, specific and scannable |
| **Priority** | `High` / `Medium` / `Low` (default Medium if unset) |
| **Estimate** | Integer minutes **15–60**. Positive whole minutes only. Over 60 → split; under 15 → merge |
| **Status** | Default **`To Do`**. Honor an explicitly requested valid status: `To Do`, `Plan`, `Working`, `Blocker`, `Done` |
| **Description** | Plain summary + `**Prompt:**` + 3–7 checklist items (format below) |
| **Due date / time** | Only when **explicitly assigned** per Task; goal-level deadlines do **not** auto-apply |
| **Client / Project / Epic** | Qualified hierarchy for the plan (binding defaults + inferred Epics) |

### Status and Estimate (critical)

- **Estimate never implies workflow status `Plan`.** App “Planned” means estimate is set; status is independent.
- Default every generated task to status `To Do` unless the user explicitly asked for another valid status.
- Do not switch status to `Plan` merely because an estimate is present.

### Description format

```
[1-3 sentence high-level summary. Non-technical. What & why only.]

**Prompt:**
• Technical point 1 — reference actual files, functions, or domain terms from context
• Technical point 2 — describe exact behaviour or outcome expected
• Technical point 3 — include edge cases, constraints, or acceptance criteria

- [ ] Checklist step 1
- [ ] Checklist step 2
- [ ] Checklist step 3

**Dependencies:**
None
```

Rules:

- Opening summary: plain English
- `**Prompt:**` block: specific, for AI agents, grounded in context
- Checklist (`- [ ]`): **3–7** concrete steps, after a blank line
- `**Dependencies:**` section: always present for multi-Task plans (see below)

### Dependencies (MVP text contract)

- Use a consistent `**Dependencies:**` section in Task descriptions.
- In **preview**: `None` or **blocker titles** (human-readable).
- After blockers are created: rewrite remaining Task descriptions to use **stable IDs** where available before those Tasks are created.
- **Create in topological order** (dependency order): blockers first.
- **Reject cycles** before any writes. If a cycle is detected, stop, show the cycle in the preview/error, create **nothing**.
- No native Dependency entity.

### Shape-specific planning

**1. Standalone Task**

- One Task only.
- Preview still required (inferred scope = Standalone Task).
- On confirm: create via `add-task` with the same field rules as the `add-task` skill.
- No Epic required unless the user named one.

**2. Feature/Epic**

- One Epic name (feature maps to Epic).
- Full detailed Task list under that Epic (15–60 min each).

**3. Existing Epic expansion**

- Resolve Epic by name under the bound Project (and Client). Do not create a second Epic with the same intent.
- Bounded Task set only for the expansion request.

**4. Project-scale plan**

- Ordered list of Epics (roadmap) in preview.
- Detailed 15–60 minute Tasks **only for the first actionable Epic**.
- **Do not create placeholder** Tasks for later Epics.
- Durable roadmap file persistence, remote reconciliation, idempotent retry, and later Epic expansion are **out of scope** here — **issue #4** owns those. This MVP shows the ordered Epic roadmap in preview and creates ordered missing Epics + first-Epic Tasks only.

---

## Step 4 — Mandatory preview (before any remote writes)

**Always preview.** Never skip the preview. **Creates nothing until** one explicit
confirmation. Applies to **all** shapes, including standalone Tasks.
**No writes before confirmation.**

```
## 📋 Plan-work preview
**Inferred scope:** Standalone Task | Feature/Epic | Existing Epic expansion | Project-scale
**Client:** [Client Name]
**Project:** [Project Name]
**Epic hierarchy:**
  - [Epic 1]  (detail: yes | roadmap only)
  - [Epic 2]  (roadmap only) …
**Total Tasks (to create now):** N  |  **Total effort:** X min
**Dependencies:** noted per Task (None or blocker titles)

---

### Epic: [Name]  — detailed
#### Task 1 — [Action-oriented title]
- **Priority:** High/Medium/Low
- **Estimate:** X min
- **Status:** To Do
- **Dependencies:** None | [blocker title, …]
- **Description:** [1-3 sentence plain summary]
- **Prompt:**
  • Technical point 1
  • Technical point 2
- **Checklist:**
  - [ ] Step 1
  - [ ] Step 2
  - [ ] Step 3

---

### Epic: [Later epic] — roadmap only (no Tasks this run)
- Outcome / boundary (brief)
```

Include due date/time lines **only when set** for that Task.

Then ask:

> **Does this plan look right? Reply `yes` to create the previewed records, or tell me what to change.**

### Rejection / change

- If the user **rejects** or requests a **change**: create **nothing**; regenerate an **updated preview** and wait again.
- Cancellation at preview: create **nothing**; preserve the original request for retry.

Confirmation is **one write gate** for the entire preview.

---

## Step 5 — On confirmation (create)

When the user says `yes` (or clear equivalent), perform remote writes in order.

### 5.1 Resolve / create Epics first

For every Epic that must exist for this create set (Feature/Epic shape; all
ordered missing Epics on Project-scale; none when reusing an existing Epic that
already resolves):

```bash
~/.local/bin/add-epic --name "Epic name" --project "Project" [--client "Client"] --create
```

- Capture printed Epic / Project / Client IDs.
- **Epic before Tasks:** never create Tasks under a missing Epic.
- **Never use dummy Tasks as probes** for hierarchy resolution.

### 5.2 Create Tasks (topological order)

CLI: `~/.local/bin/add-task` (or `add-task` on `PATH`). Reuses the `add-task`
contract. `add-task` re-checks binding.

```bash
add-task \
  --title "Task title here" \
  --description "Summary.\n\n**Prompt:**\n• …\n\n- [ ] Step 1\n\n**Dependencies:**\nNone" \
  --client "ClientName" \
  --project "ProjectName" \
  --epic "EpicName" \
  --priority Medium \
  --estimate 30 \
  --status "To Do"
```

- Pass `--status` as resolved (default `To Do`).
- Pass `--due-date` / `--due-time` only when present on that Task.
- Omit unset optional flags.
- After creating a blocker Task, use its **stable ID** in dependent Task
  `**Dependencies:**` sections when available.
- **Project-scale:** create ordered missing Epics; create detailed Tasks only for
  the **first actionable Epic**. Do not create placeholder Tasks for later Epics.

### 5.3 Done summary (exact reporting)

Report exactly what was created/resolved:

```
✅ plan-work complete
**Scope:** [inferred scope]
**Client / Project:** … (IDs if returned)
**Epics resolved/created:**
  → [Epic name] (ID: …) [created|resolved]
**Tasks created:**
  → [title] (ID: …) …
**Total estimate:** X min
**Next Epic awaiting detailed expansion:** [name or —]
```

### 5.4 Partial write failure

If a create fails after some records succeeded:

1. Report **successful** records (names + IDs returned).
2. **Stop** further writes.
3. Do not silently retry or invent reconciliation.
4. Durable idempotent reconciliation is **issue #4**.

---

## Secrets policy

Never log or echo Supabase credentials, API keys, or Authorization headers.
Never put secrets in Task descriptions, previews, or summaries.

---

## Rules (checklist)

- **Binding first:** `setup-repo-binding --check` before planning that will create; interactive setup then resume original request; non-interactive stop with remediation
- Valid binding: **add no extra** binding question or confirmation
- Infer scope; at most one clarifying question when materially ambiguous
- Four shapes only: Standalone Task, Feature/Epic, Existing Epic expansion, Project-scale
- Features map to Epics; no Feature / Subtask / native Dependency entities
- Mandatory preview for every invocation; **no writes before confirmation**
- Rejection/change: creates nothing; regenerates preview
- Tasks: action-oriented titles; 15–60 min; default `To Do`; estimate never implies `Plan`; schedules only when explicitly assigned; summary + `**Prompt:**` + 3–7 checklist items + `**Dependencies:**`
- Create Epics via `add-epic --create`, Tasks via `add-task`; topological order; reject cycles before writes
- Project-scale: ordered Epics + first actionable Epic Tasks only; no placeholder Tasks for later Epics
- Partial failure: report success, stop; issue #4 owns retry/reconciliation and durable roadmap persistence
- Never invent hierarchy; ambiguous names fail closed
- Never create throwaway/dummy Tasks as probes
- Domain terms from CONTEXT.md when present

</what-to-do>
