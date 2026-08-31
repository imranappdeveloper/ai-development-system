---
name: log-chat-task
description: Extract actionable tasks, features, bugs, or work logs from the active conversation context and create/complete a Task in AI Task Manager with time logs. Use when the user asks to "log chat task", "log-chat-task", "add task from chat", "create task from chat", or "log work from this conversation".
---

<what-to-do>
Extract actionable work items, feature specifications, bug details, or activity logs from the active chat context and create a Task in AI Task Manager using `~/.local/bin/add-task` (or `scripts/add-task.sh`).

## Step 0 — Repository binding preflight (required)

A **repository planning binding** is required before any Task is created (`DEFAULT_CLIENT` + `DEFAULT_PROJECT` in `.ai-task-manager`).

```bash
setup-repo-binding --check
# or: ~/.local/bin/setup-repo-binding --check
# or: scripts/setup-repo-binding.sh --check
```

- **Exit 0 (valid binding):** Continue immediately.
- **Missing/invalid (interactive):** Prompt `setup-repo-binding` and resume task intake on success.
- **Missing/invalid (non-interactive):** Stop safely and print exact remediation.

## Step 1 — Context Analysis & Field Extraction

Analyze the recent conversation transcript and extract key task details:

1. **Title (`--title`):**
   - Synthesize a concise, clear 4-8 word title summarizing the primary objective or activity discussed.
   - Avoid generic titles like "Chat Task" or "Discussion". Be specific (e.g., "Implement User Auth Token Refresh", "Fix Layout Overflow on Dashboard").

2. **Description (`--description`):**
   - Summarize the chat context into a structured markdown description. When a log duration is provided or calculated from conversation time, apply a **2x multiplier** to actual elapsed minutes to account for typing and cognitive thinking time, with a **10-minute minimum** (e.g. 10m actual $\to$ 20m logged; 3m actual $\to$ 10m logged). When calculating the start time, subtract the logged duration from the current completion time (e.g., if completion time is 7:00 PM and duration is 20m, start time is 6:40 PM):
     ```markdown
     ### Context & Objective
     <Brief summary of what was discussed and agreed upon>

     ### Key Deliverables / Details
     - <Item 1 from chat>
     - <Item 2 from chat>

     ### Time Log / Duration
     - Time: <Start Time> to <End Time> (<Duration>) (e.g. 6:30 PM to 7:00 PM (30 minutes))
     - Date: <YYYY-MM-DD>

     ### Verification Criteria
     - <Verification condition discussed>
     ```

3. **Priority (`--priority`):**
   - Infer `High`, `Medium`, or `Low` based on explicit urgency mentioned in chat, or default to `Medium`.

4. **Estimate (`--estimate`):**
   - Infer total minutes if discussed, or default to a reasonable estimate based on scope (e.g., `30` or `60` minutes).

5. **Due Date / Time (`--due-date` / `--due-time`):**
   - Extract explicitly mentioned dates/deadlines, or omit if none specified.

6. **Hierarchy Flags (`--client`, `--project`, `--epic`):**
   - Use current repo binding defaults unless explicit overrides were requested in chat.

## Step 2 — Task Creation & Completion

1. Execute `add-task` CLI with the extracted fields:

```bash
~/.local/bin/add-task \
  --title "<Extracted Title>" \
  --description "<Formatted Description including Time Log>" \
  --priority <High|Medium|Low> \
  --estimate <Minutes>
```

2. **Log & Complete Task (When log time is provided, e.g. `log : 30m`):**
   When the user provides a log duration (e.g. `log : 30m`), immediately log the work and advance the task to `Complete`:

```bash
update-task \
  --id "<Task ID>" \
  --work-log <Minutes> <YYYY-MM-DD> "<Summary of completed work>" \
  --step Complete
```

## Step 3 — Summary Report

Report the result to the user with:
- Task ID
- Title
- Client & Project
- Process Step (`Complete` if work logged, otherwise `To Do`)
- Logged Time / Duration in Description
- Assigned Priority & Estimate

</what-to-do>
