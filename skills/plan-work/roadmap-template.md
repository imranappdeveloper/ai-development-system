---
# plan-work Project roadmap template (v1)
# Owned by skills/plan-work. Agents copy this structure to:
#   work/plans/<project-slug>.md
# in the bound source repository after mandatory preview confirmation.
# Never store credentials, API keys, auth headers, or raw config secrets.
roadmap_version: 1
client_name: "{{CLIENT_NAME}}"
client_id: "{{CLIENT_ID_OR_EMPTY}}"
project_name: "{{PROJECT_NAME}}"
project_id: "{{PROJECT_ID_OR_EMPTY}}"
project_slug: "{{PROJECT_SLUG}}"
created_at: "{{ISO8601_CREATED}}"
updated_at: "{{ISO8601_UPDATED}}"
---

# Project roadmap: {{PROJECT_NAME}}

Bound planning artifact for **plan-work**. Human-readable Markdown with
machine-stable keys for idempotent retries and progressive Epic expansion.

## Planning states

### Epic states

| State | Meaning |
|-------|---------|
| `roadmap` | On ordered roadmap; Tasks not detailed yet |
| `detailed` | Local Task plan present; remote Tasks may still be missing |
| `creating` | Remote create/resolve in progress |
| `created` | Remote Epic ID known; all planned Tasks for this Epic are `created` |
| `partial` | Some remote successes; remaining work incomplete |

Allowed transitions (summary): `roadmap → detailed → creating → created|partial`;
`partial → creating → created` on retry; never `created → roadmap`.

### Task states

| State | Meaning |
|-------|---------|
| `planned` | Local detailed plan only |
| `created` | Remote Task ID recorded |

Allowed transition: `planned → created` only.

## Reconciliation

Before every write or retry:

```bash
list-epics --client "{{CLIENT_NAME}}" --project "{{PROJECT_NAME}}" --json
list-tasks --client "{{CLIENT_NAME}}" --project "{{PROJECT_NAME}}" --json
```

Prefer recorded `remote_epic_id` / `remote_task_id`. Otherwise adopt only on a
unique safe name/title match; fail closed on ambiguity or material conflicts.
Report remote-only records as drift; do not delete them.

---

## Epic: {{EPIC_NAME}}

```yaml
local_key: epic-1
order: 1
name: "{{EPIC_NAME}}"
outcome: "{{OUTCOME}}"
boundaries: |
  {{BOUNDARIES_AND_NON_GOALS}}
acceptance_criteria:
  - "{{CRITERION_1}}"
  - "{{CRITERION_2}}"
state: detailed   # roadmap | detailed | creating | created | partial
remote_epic_id: ""
```

### Tasks

#### Task: {{TASK_TITLE}}

```yaml
local_key: task-1-1
title: "{{TASK_TITLE}}"
estimate: 30
priority: Medium
status: "To Do"
schedule: none    # or due_date / due_time when explicitly assigned
depends_on_local: []
depends_on_remote: []
state: planned    # planned | created
remote_task_id: ""
```

**Description:**

```
{{ONE_TO_THREE_SENTENCE_SUMMARY}}

**Prompt:**
• {{TECHNICAL_POINT_1}}
• {{TECHNICAL_POINT_2}}
• {{TECHNICAL_POINT_3}}

- [ ] {{CHECKLIST_STEP_1}}
- [ ] {{CHECKLIST_STEP_2}}
- [ ] {{CHECKLIST_STEP_3}}

**Dependencies:**
None
```

---

## Epic: {{LATER_EPIC_NAME}}

```yaml
local_key: epic-2
order: 2
name: "{{LATER_EPIC_NAME}}"
outcome: "{{OUTCOME}}"
boundaries: |
  {{BOUNDARIES_AND_NON_GOALS}}
acceptance_criteria:
  - "{{CRITERION_1}}"
state: roadmap
remote_epic_id: ""
```

### Tasks

_(none — roadmap only; expand later via plan-work “expand next Epic” or named expansion)_
