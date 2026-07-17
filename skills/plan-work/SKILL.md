---
name: plan-work
description: >
  Bundled orchestration skill above plan-task and add-task for large planning,
  new Project planning, Epic/feature planning, existing Epic expansion, and general
  “plan work” requests. From any bound source repository it gathers bounded context,
  infers work scale, previews a qualified Client → Project → Epic → Task hierarchy,
  and creates nothing until one explicit confirmation. For Project-scale work it
  persists an ordered Epic roadmap at work/plans/<project-slug>.md, details only the
  first actionable Epic initially, and later expands the next or a named Epic with
  remote list-epics/list-tasks reconciliation so retries never duplicate records.
---

<what-to-do>

Orchestration planner for AI Task Manager. Positioned **above** `plan-task` and
`add-task`. Infers work scale, shows a mandatory preview, then creates hierarchy
and Tasks only after confirmation. Field and Task-format contracts reuse
`plan-task`; single-Task creates reuse the `add-task` contract. Never invent
hierarchy. Never set system-managed fields.

For **Project-scale** work this skill owns durable progressive roadmaps:
`work/plans/<project-slug>.md`, remote reconciliation via `list-epics --json` /
`list-tasks --json`, atomic checkpoints, and later Epic expansion without
duplicating remote Epics or Tasks.

## Triggers

Use this skill when the user asks to:

- **plan work** / `plan-work` / “plan this work”
- **large planning** or multi-Epic product planning
- **new Project planning** / “plan this project”
- **Epic** or **feature** planning that needs multiple Tasks
- **expand an Epic** / “expand next Epic” / “plan next Epic” / named Epic expansion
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
6. Existing roadmap when present: `work/plans/<project-slug>.md` (see **Roadmap path and slug**)

Do not free-roam the whole tree. Prefer domain language: Client, Project, Epic, Task.

On **Epic expansion** runs, re-run this bounded refresh so Task details can adapt to
the current implementation before generating or refreshing the selected Epic’s plan.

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
| **3. Existing Epic expansion** | User names or context resolves an existing Epic (with or without a saved roadmap) | Reuse the resolved Epic; add a **bounded** set of detailed Tasks; when a Project roadmap exists, prefer the expansion algorithm below |
| **4. Project-scale plan** | New or large Project with multiple Epics | Ordered **Epic roadmap**; detailed Tasks **only for the first actionable Epic**; persist at `work/plans/<project-slug>.md` after confirmation |

### Expansion request detection (Project roadmap present)

When `work/plans/<project-slug>.md` exists for the bound Project, treat these as
**expansion** (not a full new Project-scale plan):

- “expand next Epic” / “plan next Epic”
- “expand Epic \<name\>” / “plan Epic \<name\>” / named Epic expansion when the name or local key uniquely matches a roadmap entry

If no matching roadmap exists, fall through to shapes 2–3 as appropriate.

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
- After remote IDs exist, dependency references use stable remote Task IDs (and may still note local keys for readability).

### Shape-specific planning

**1. Standalone Task**

- One Task only.
- Preview still required (inferred scope = Standalone Task).
- On confirm: create via `add-task` with the same field rules as the `add-task` skill.
- No Epic required unless the user named one.
- No roadmap file required.

**2. Feature/Epic**

- One Epic name (feature maps to Epic).
- Full detailed Task list under that Epic (15–60 min each).
- Optional: if a Project roadmap already exists and this Epic is on it, prefer expansion flow.

**3. Existing Epic expansion**

- Resolve Epic by name under the bound Project (and Client). Do not create a second Epic with the same intent.
- Bounded Task set only for the expansion request.
- When `work/plans/<project-slug>.md` exists, use **Later expansion flow**.

**4. Project-scale plan**

- Ordered list of Epics (complete roadmap).
- Detailed 15–60 minute Tasks **only for the first actionable Epic**.
- **Do not create placeholder** Tasks for later Epics.
- After confirmation: atomic local roadmap write, remote reconcile via `list-epics` /
  `list-tasks` JSON, create/resolve ordered Epics, create first-Epic Tasks, checkpoint
  IDs after every success (see **Initial Project-scale flow**).

---

## Roadmap path and slug

**Path (source repository):** `work/plans/<project-slug>.md`

**Slug derivation** from the **canonical bound Project name** (`DEFAULT_PROJECT`):

1. Trim leading/trailing whitespace
2. Lowercase
3. Replace any run of characters outside `[a-z0-9]` with a single hyphen `-`
4. Collapse multiple hyphens; strip leading/trailing hyphens
5. If the result is empty, fail closed with an actionable error (invalid Project name for path use)

Examples: `Mobile App` → `mobile-app`; `Website` → `website`; `Acme_API v2` → `acme-api-v2`.

Ensure `work/plans/` exists before writing. If the path is not writable, stop with
an actionable message; create **nothing** remote if the roadmap cannot be persisted
when Project-scale requires it.

**Template asset (owned by this skill):**

`skills/plan-work/roadmap-template.md`

Copy structure from that template when creating a new roadmap. Do not invent a
second schema.

---

## Roadmap schema (human-readable + machine-stable)

Roadmaps are Markdown with a YAML frontmatter block and ordered Epic sections.
Machine-stable keys (local keys, states, remote IDs, order) enable retries without
re-guessing intent.

### Frontmatter (required)

```yaml
---
roadmap_version: 1
client_name: "<canonical Client name>"
client_id: "<id or empty>"
project_name: "<canonical Project name>"
project_id: "<id or empty>"
project_slug: "<slug>"
created_at: "<ISO-8601>"
updated_at: "<ISO-8601>"
---
```

### Epic entry (each ordered Epic)

Record for every Epic on the roadmap:

| Field | Purpose |
|-------|---------|
| `local_key` | Stable local key (e.g. `epic-1`, never renumber silently) |
| `order` | 1-based integer order on the roadmap |
| `name` | Canonical Epic display name |
| `outcome` | What success looks like |
| `boundaries` / non-goals | Explicit out-of-scope |
| `acceptance_criteria` | Checklist or bullets |
| `state` | Planning state (see state machine) |
| `remote_epic_id` | Task Manager Epic ID when known; empty until resolved/created |
| `tasks` | Detailed Task plan when expanded; empty for roadmap-only Epics |

### Task entry (under an expanded Epic)

| Field | Purpose |
|-------|---------|
| `local_key` | Stable local key (e.g. `task-1-2`) |
| `title` | Action-oriented title |
| `description` | Full description contract (summary + Prompt + checklist + Dependencies) |
| `estimate` | Minutes 15–60 |
| `priority` | High / Medium / Low |
| `status` | Workflow status (default `To Do`) |
| `schedule` | Explicit due date/time only if assigned; else none |
| `depends_on_local` | Local keys of blocker Tasks |
| `depends_on_remote` | Remote Task IDs after blockers exist |
| `state` | `planned` or `created` |
| `remote_task_id` | Task Manager Task ID when known |

### Secrets policy for roadmaps

Roadmaps and skill output **never** contain credentials, API keys, auth headers,
Supabase URLs with embedded secrets, or raw config secrets. Redact if a model
accidentally drafts them.

---

## Planning state machine

Keep vocabulary small.

### Epic states

| State | Meaning |
|-------|---------|
| `roadmap` | On ordered roadmap; not yet detailed into Tasks |
| `detailed` | Detailed Task plan present locally; remote Tasks may still be missing |
| `creating` | Remote create/resolve in progress for this Epic or its Tasks |
| `created` | Epic remote ID known and all planned Tasks for this Epic are `created` |
| `partial` | Some remote creates succeeded; others failed or remain missing |

**Allowed transitions:**

```
roadmap → detailed → creating → created
                  ↘ creating → partial
detailed → creating → partial → creating → created   (retry)
roadmap → creating → created                          (Epic resolved/created before detail, rare)
partial → detailed                                    (re-plan missing Tasks after context refresh; preserve created Task IDs)
```

Never transition `created` → `roadmap`. Never delete remote IDs from the roadmap
without an explicit drift conflict report.

### Task states

| State | Meaning |
|-------|---------|
| `planned` | In the local detailed plan; not confirmed remote |
| `created` | Remote Task ID recorded and confirmed |

**Allowed transitions:** `planned → created` only.

---

## Atomic roadmap writes

- Write the roadmap **only after** the mandatory preview is confirmed.
- Rejection or cancellation leaves any existing roadmap **unchanged**.
- **Atomic write:** write the full document to a temporary file in the same
  directory (e.g. `work/plans/<project-slug>.md.tmp.<pid>`), then **rename** over
  the destination. Never leave a truncated roadmap as the canonical path.
- After **each** successful remote create or unique resolve, **checkpoint**: update
  the in-memory plan with the returned ID and state, then atomically rewrite the
  roadmap file again.
- On Project-scale first run: first atomic write after confirmation stores the
  planned roadmap (first Epic `detailed` or `creating`, later Epics `roadmap`)
  **before** remote creates, then checkpoint after each remote success.

---

## Remote reconciliation foundation

Before **every** write batch and before retries, refresh remote state:

```bash
list-epics --client "ClientName" --project "ProjectName" --json
list-tasks --client "ClientName" --project "ProjectName" --json
# Optional Epic filter when reconciling one Epic's Tasks:
list-tasks --client "ClientName" --project "ProjectName" --epic "EpicName" --json
```

JSON contracts (stable fields used for adoption):

**list-epics --json** array elements:

- `epic_id`, `epic_name`, `project_id`, `project_name`, `client_id`, `client_name`

**list-tasks --json** array elements:

- `task_id`, `title`, `description`, `status`, `estimate_minutes`, `due_date`, `due_time`
- `client_id`, `client_name`, `project_id`, `project_name`, `epic_id`, `epic_name`

Creation continues through:

```bash
add-epic --name "Epic name" --project "Project" [--client "Client"] --create
add-task --title "..." --description "..." --client "..." --project "..." --epic "..." ...
```

Do **not** modify Task Manager app files from this OS repository. Do **not**
perform direct remote deletes or updates of existing Epics/Tasks from this skill.

---

## Idempotency and adoption rules

Always prefer recorded stable remote IDs in the roadmap.

### Epic adoption

1. If `remote_epic_id` is set and appears in `list-epics` JSON → **resolved** (use it).
2. If `remote_epic_id` is set but **missing** from the list → **drift/conflict**: report;
   do **not** silently recreate until uniquely reconciled.
3. If `remote_epic_id` is empty: adopt an existing Epic only on **one unique**
   case-insensitive match of canonical `epic_name` within the qualified Project.
4. Zero matches → create via `add-epic --create`.
5. Multiple name matches → **fail closed**; report conflict; never guess.

### Task adoption

1. If `remote_task_id` is set and appears in `list-tasks` (same Epic when known) → **resolved**.
2. If `remote_task_id` is set but missing → **drift/conflict**; do not silently recreate.
3. If empty: adopt only on **one unique exact normalized title** match within the
   **same Epic**. Normalization: trim; collapse internal whitespace; case-sensitive
   exact title match against remote `title` after trim (titles are user-visible;
   do not fuzzy-match).
4. Zero matches → create via `add-task`.
5. Multiple title matches **or** a single title match with **materially conflicting**
   fields (e.g. different Epic, or description/status/estimate that clearly indicates
   a different Task) → **fail closed**; report conflict; never overwrite remote records.

### Drift (remote vs local)

- Remote Epics/Tasks present but not in the roadmap → report as **drift** (informational);
  do **not** delete or modify them.
- Local records whose stored remote ID no longer exists → **drift/conflict** as above.

### Partial failure and retry

1. Checkpoint every successful create/resolve into the roadmap (atomic rename).
2. Mark the affected Epic `partial`.
3. Report exact successes (names + IDs), the failure, and the **next retry action**
   (first missing dependency-safe record).
4. **Stop** further writes in this run.
5. On re-run: `list-epics` / `list-tasks` again; skip records already confirmed
   remotely; continue from the first missing dependency-safe record.

### Dependency safety

- Reject cycles **before** any writes.
- Create in topological order.
- After blockers exist, set `depends_on_remote` and rewrite `**Dependencies:**` to
  stable remote IDs before creating dependents.

---

## Step 4 — Mandatory preview (before any remote writes or roadmap writes)

**Always preview.** Never skip the preview. **Creates nothing until** one explicit
confirmation. Applies to **all** shapes, including standalone Tasks and expansions.
**No remote writes and no local roadmap writes before confirmation.**

```
## 📋 Plan-work preview
**Inferred scope:** Standalone Task | Feature/Epic | Existing Epic expansion | Project-scale | Epic expansion (next|named)
**Client:** [Client Name]
**Project:** [Project Name]
**Roadmap path:** work/plans/<project-slug>.md  (when Project-scale or expansion)
**Epic hierarchy:**
  - [Epic 1]  (detail: yes | roadmap only | expand delta)
  - [Epic 2]  (roadmap only) …
**Total Tasks (to create now):** N  |  **Total effort:** X min
**Dependencies:** noted per Task (None or blocker titles)
**Reconciliation:** list-epics/list-tasks will run before writes; adopt unique matches only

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
- Acceptance criteria (brief)
```

### Expansion delta preview

When expanding, show a **mandatory delta preview**:

- Selected Epic (order, local key, name)
- Tasks already `created` (title + remote ID) — will be preserved
- New `planned` Tasks to add
- Tasks whose plan text will refresh **without** changing remote IDs
- Explicit statement: no duplicate creates for adopted remote matches

Include due date/time lines **only when set** for that Task.

Then ask:

> **Does this plan look right? Reply `yes` to create the previewed records, or tell me what to change.**

### Rejection / change

- If the user **rejects** or requests a **change**: create **nothing**; leave roadmap
  unchanged; regenerate an **updated preview** and wait again.
- Cancellation at preview: create **nothing**; preserve the original request for retry.

Confirmation is **one write gate** for the entire preview (roadmap + remote).

---

## Step 5 — On confirmation (create)

When the user says `yes` (or clear equivalent), perform local + remote writes
per the active shape.

### 5.0 Project-scale / expansion — pre-write sequence

1. Ensure `work/plans/` is writable.
2. Atomically write/update the roadmap to the planned/detailed state (no remote IDs yet for new rows).
3. Run `list-epics --json` and `list-tasks --json` (optionally filtered).
4. Reconcile adoption per rules above; update roadmap checkpoints for pure resolves.
5. Proceed with creates only for still-missing records.

### 5.1 Resolve / create Epics first

For every Epic that must exist for this create set (Feature/Epic shape; all
ordered missing Epics on Project-scale; expansion when Epic not yet remote):

```bash
~/.local/bin/add-epic --name "Epic name" --project "Project" [--client "Client"] --create
```

- Capture printed Epic / Project / Client IDs.
- **Epic before Tasks:** never create Tasks under a missing Epic.
- **Never use dummy Tasks as probes** for hierarchy resolution.
- After each success or unique resolve: set `remote_epic_id`, advance state, **atomic checkpoint**.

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
- After each Task create or unique adopt: set `remote_task_id`, `state: created`,
  **atomic checkpoint**.

### 5.3 Done summary (exact reporting)

Report exactly what was created/resolved:

```
✅ plan-work complete
**Scope:** [inferred scope]
**Client / Project:** … (IDs if returned)
**Roadmap:** work/plans/<project-slug>.md
**Epics resolved/created:**
  → [Epic name] (ID: …) [created|resolved]
**Tasks created:**
  → [title] (ID: …) …
**Total estimate:** X min
**Remaining roadmap Epics:** [names still roadmap/detailed/partial]
**Next Epic awaiting detailed expansion:** [name or —]
**Drift (if any):** [remote-only records / ID conflicts]
```

### 5.4 Partial write failure

If a create fails after some records succeeded:

1. Ensure successful records are **checkpointed** in the roadmap (IDs + states).
2. Mark affected Epic `partial`.
3. Report **successful** records (names + IDs returned).
4. Report the failure and **next retry action** (first missing dependency-safe record).
5. **Stop** further writes.
6. Do not invent reconciliation beyond the adoption rules; re-run plan-work to continue.

---

## Initial Project-scale flow (algorithm)

1. **Binding preflight** (Step 0).
2. **Bounded context refresh** (Step 1), including slug + optional existing roadmap detection.
3. Infer **Project-scale**; build ordered Epic roadmap; detail **only** the first actionable Epic.
4. Reject dependency cycles in the detailed Task graph.
5. **Mandatory preview** — no local or remote writes.
6. On confirmation: **atomic create** of `work/plans/<project-slug>.md` in planned state
   (first Epic `detailed`, others `roadmap`).
7. `list-epics --json` + `list-tasks --json`; adopt unique matches; checkpoint resolves.
8. For each ordered Epic missing remotely: `add-epic --create` → checkpoint ID (`creating`/`created` as appropriate).
9. Never create placeholder Tasks for later Epics.
10. Create first-Epic Tasks in topological order → checkpoint each ID.
11. When first Epic’s Tasks all `created`, set that Epic `created` (or `partial` on failure).
12. Report created/resolved records, remaining roadmap Epics, and next expansion.

---

## Later expansion flow (algorithm)

Triggers: “expand next Epic”, “plan next Epic”, or a **named** Epic expansion when
a matching roadmap exists.

1. Binding preflight.
2. Read `work/plans/<project-slug>.md`; fail if missing when the user insisted on expansion of a saved roadmap.
3. **Refresh bounded repository context** so details adapt to current implementation.
4. **Select Epic:**
   - **Next:** lowest `order` among Epics whose state is not `created` and that still
     need detail or Task creates (`roadmap`, `detailed`, or `partial` with missing Tasks).
   - **Named:** unique match on Epic name (case-insensitive) **or** exact `local_key`.
   - Ambiguous name / key → **fail closed**; do not expand.
5. Generate or refresh the selected Epic’s detailed Tasks:
   - Preserve already-`created` Task records and remote IDs.
   - Add only new planned Tasks; do not invent duplicates of created titles.
6. **Mandatory delta preview** (no writes).
7. On confirmation: atomic persist detailed plan; `list-epics` / `list-tasks`;
   create only missing Tasks; checkpoint each success.
8. Report results and the next remaining roadmap Epic.

---

## Secrets policy

Never log or echo Supabase credentials, API keys, or Authorization headers.
Never put secrets in Task descriptions, previews, summaries, or roadmap files.

---

## Boundaries (non-goals)

- No database schema or Flutter UI changes.
- No Project/Epic metadata columns in the Task Manager app.
- No Feature / Subtask / native Dependency records.
- No direct remote deletes or updates of Epics/Tasks.
- Do not modify Task Manager app files in this OS repository.
- Preserve unrelated work and `scripts/setup-graphify.sh`.

---

## Rules (checklist)

- **Binding first:** `setup-repo-binding --check` before planning that will create; interactive setup then resume original request; non-interactive stop with remediation
- Valid binding: **add no extra** binding question or confirmation
- Infer scope; at most one clarifying question when materially ambiguous
- Four shapes only: Standalone Task, Feature/Epic, Existing Epic expansion, Project-scale (+ expansion when roadmap exists)
- Features map to Epics; no Feature / Subtask / native Dependency entities
- Mandatory preview for every invocation; **no remote or roadmap writes before confirmation**
- Rejection/change: creates nothing; roadmap unchanged; regenerates preview
- Tasks: action-oriented titles; 15–60 min; default `To Do`; estimate never implies `Plan`; schedules only when explicitly assigned; summary + `**Prompt:**` + 3–7 checklist items + `**Dependencies:**`
- Create Epics via `add-epic --create`, Tasks via `add-task`; topological order; reject cycles before writes
- Project-scale: ordered Epics + first actionable Epic Tasks only; no placeholder Tasks for later Epics
- Persist roadmap at `work/plans/<project-slug>.md`; slug from canonical Project name; template `skills/plan-work/roadmap-template.md`
- Atomic roadmap writes (temp + rename); checkpoint after every remote success
- Reconcile with `list-epics --json` and `list-tasks --json` before writes/retries
- Unique adoption only; conflicts and drift fail closed / report; never guess or overwrite
- Partial failure: checkpoint, mark `partial`, report successes/failure/next retry, stop
- Expand next or named Epic with delta preview; preserve created Task IDs
- Never invent hierarchy; ambiguous names fail closed
- Never create throwaway/dummy Tasks as probes
- Domain terms from CONTEXT.md when present
- Secrets never in roadmaps or output

</what-to-do>
