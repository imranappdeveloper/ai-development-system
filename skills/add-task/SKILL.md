---
name: add-task
description: Global task manager intake tool to add new tasks to the task manager. Use this skill when the user wants to add a task, schedule an item of work, or when a task should be captured from the current context.
---

<what-to-do>
Extract user-settable task fields from the request and create the task with `~/.local/bin/add-task` (symlink to the app’s `scripts/add-task.sh`). Never invent hierarchy. Never set system-managed fields.

## Step 0 — Repository binding preflight (required)

A **repository planning binding** is required before any Task is created. Binding is the Client-qualified default Project pair in the source repository’s `.ai-task-manager`:

```ini
DEFAULT_CLIENT=ClientName
DEFAULT_PROJECT=ProjectName
```

Both must be present and resolve to the **same** qualified Project (Project under that Client). `DEFAULT_EPIC` remains optional and is not part of the binding.

The Task Manager CLI also enforces this (`add-task` calls the same check). Skills must not skip it or use Task creation as a probe.

### Check

```bash
setup-repo-binding --check
# or: ~/.local/bin/setup-repo-binding --check
# or: scripts/setup-repo-binding.sh --check  (from the AI Task Manager install)
```

| Result | Action |
|--------|--------|
| **Exit 0 (valid binding)** | Continue immediately. Add **no extra question or confirmation** about binding. |
| **Missing/invalid + interactive** | See interactive setup below, then **resume the original user request**. |
| **Missing/invalid + non-interactive** | **Stop.** Do not prompt, infer Client/Project, create hierarchy, or create a Task. Print exact remediation (below). |
| **User cancels setup** | Create **nothing**. Preserve the original user request / parsed fields for a later retry. Do not partially invent hierarchy. |

### Interactive missing/invalid binding

1. Briefly explain that this repository needs a Client → Project binding before Task intake.
2. **Preserve** the original user request and any fields already parsed (title, description, priority, estimate, status, due date/time, epic override, etc.). Do not ask the user to restate the task.
3. Invoke:
   ```bash
   setup-repo-binding
   ```
   The CLI lists Client-qualified Projects, allows select or create (`add-client` / `add-project` under the hood), and writes `.ai-task-manager` atomically.
4. On **success**, **resume** automatically: re-run the create path with the same parsed goal/fields and the new binding (flags still override defaults for one invocation). Do not re-prompt for the original task content.
5. On **failure or cancellation**, stop with no Task created; original request remains available for retry.

Related CLI (do not use as a Task probe):

```bash
list-clients
list-projects [--client "Client"]
add-client --name "Name" [--create]
add-project --name "Name" --client "Client" [--create]
setup-repo-binding
setup-repo-binding --check
```

### Non-interactive missing/invalid binding

Stop safely with this exact remediation direction (adapt path only if the Task Manager scripts live elsewhere):

```text
Repository planning binding required (DEFAULT_CLIENT + DEFAULT_PROJECT in .ai-task-manager).
Run interactively in the source repository:

  setup-repo-binding

Then retry the original request. Non-interactive runs never prompt, infer, or create hierarchy.
```

Do **not** call `add-client` / `add-project` / `add-task` to “discover” hierarchy in non-interactive mode.

---

## User-settable fields (only these)

| Field | CLI | Rules |
|-------|-----|--------|
| **Title** | `--title` | Required. Short summary of the work. |
| **Description** | `--description` | Optional free text. |
| **Client** | `--client` | Optional name of person/organization. Overrides `DEFAULT_CLIENT` for this invocation. Must already exist. |
| **Project** | `--project` | Optional name under a Client. Overrides `DEFAULT_PROJECT` for this invocation. Disambiguate with `--client` when names collide. |
| **Epic** | `--epic` | Optional name under a Project. Disambiguate with `--project` (and `--client` if needed) when names collide. |
| **Priority** | `--priority` | `High` \| `Medium` \| `Low`. Default: `Medium`. |
| **Status** | `--status` | Workflow only: `To Do` \| `Plan` \| `Working` \| `Blocker` \| `Done`. Default: `To Do`. |
| **Estimate** | `--estimate` | Optional positive whole minutes (integer > 0). **Independent of workflow status.** |
| **Due date** | `--due-date` | Optional `YYYY-MM-DD`. Per Task only. |
| **Due time** | `--due-time` | Optional `HH:MM` (24-hour). Per Task only. |

### Status vs planning classification

- **Workflow status** is the column the user sets (`To Do`, `Plan`, `Working`, …).
- **Planned / Unplanned** in the app is derived from whether Estimate is set — not from status `Plan`.
- Setting `--estimate` must **not** force `--status Plan`. Use `Plan` only when the user explicitly wants that workflow status.

### System-managed (never expose or set)

Do not invent, pass, or ask the user for: task `id`, `position`, `created_at`, `completed_at`, attachments, document linkage, or raw `client_id` / `project_id` / `epic_id`. The CLI resolves IDs from names and assigns position on insert.

## Hierarchy

- After a valid binding, Client → Project defaults apply when flags are omitted. Epic remains optional.
- Prefer the most specific level the user named; flags override binding defaults for a single create.
- Selecting Project or Epic may derive ancestors. Duplicate names require enough ancestor flags.
- Non-interactive: fail safely on missing, ambiguous, or inconsistent names — omit flags rather than guessing. Hierarchy ambiguity fails closed.
- Interactive terminals: the CLI may present dependent pickers when hierarchy beyond the binding is incomplete. That is fine for the **real** task being created; do **not** create a throwaway task only to resolve hierarchy.
- Local defaults from `.ai-task-manager` in the working directory:
  - `DEFAULT_CLIENT=Name` — **required** binding
  - `DEFAULT_PROJECT=Name` — **required** binding (Project under that Client)
  - `DEFAULT_EPIC=Name` — optional
  - Legacy bare `DEFAULT_PROJECT` may migrate only when unambiguous via `setup-repo-binding`; prefer explicit `DEFAULT_CLIENT` + `DEFAULT_PROJECT`.
- To ensure an Epic exists (resolve or create under a Project), use **`add-epic`**, not a dummy task:
  ```bash
  ~/.local/bin/add-epic --name "Epic name" --project "Project" [--client "Client"] --create
  ```
  Capture printed Epic / Project / Client IDs for follow-up intake. **Never create a Task as a hierarchy-resolution probe.**

## Create

1. Run **Step 0 — Repository binding preflight**. On interactive setup success, resume this create with the preserved original request/parsed fields.
2. Parse only user-settable fields. Do not invent hierarchy values.
3. Build CLI args. Example:
   ```bash
   ~/.local/bin/add-task \
     --title "Task title" \
     --description "Optional details" \
     --client "Acme" \
     --project "Website" \
     --epic "Launch" \
     --priority High \
     --status "To Do" \
     --estimate 30 \
     --due-date 2026-07-25 \
     --due-time 14:30
   ```
   Include optional flags only when the user provided (or binding/defaults apply for hierarchy). Omit `--due-date` / `--due-time` / `--estimate` / hierarchy flags when unset.
4. Run the command. Report ID, Title, and hierarchy names/IDs when printed.
5. Never log or echo Supabase credentials, API keys, or Authorization headers.
</what-to-do>
