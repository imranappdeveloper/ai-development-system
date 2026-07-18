---
name: bg-implement
description: >
  Background task implementation manager — executes task/tickets sequentially in
  the background using a subagent (Gemini) or tmux (Grok/Gemini fallback), runs /implement,
  verifies error-safety, squash-merges PRs, and reports progress & decisions in the main chat.
---

# Background Implement — Task Implementation in the Background

Processes GitHub issues/tickets in the background while updating the main chat and letting the human handle decision-making.

---

## 1. Orchestrator Mode (Main Chat Agent)

When the user invokes `/bg-implement` with a list of tickets, an epic, or `--ready` in the chat:

1. **Verify Project Bindings**: Ensure a valid client/project binding is present in `.ai-task-manager` or `ai-dev-os.yaml`.
2. **List and Confirm**: Summarize the tickets to be executed, and ask the user to confirm.
3. **Choose Runtime**:
   - **Gemini/Antigravity (Subagent Mode)**: Spawn a background subagent (using `invoke_subagent` tool with `self` and `enable_write_tools=true`).
   - **Grok / CLI fallback (Tmux Mode)**: Propose to run `bg-implement.sh --agent <grok|agy> ...` in tmux in the background.
4. **Monitor and Report**:
   - In Subagent Mode: Listen for progress events and messages from the subagent. Print concise status updates in the chat.
   - In Tmux Mode: Set a timer/schedule to check status via `bg-implement --status` or tail `work/telemetry/events.jsonl` and the agent's log.
5. **Relay Decisions**: If the background agent gets stuck or needs clarification:
   - Pause the execution queue.
   - Print the problem and options (A/B/C) to the user in the main chat.
   - Send the user's decision back to the background agent.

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
  10. AI PR Review: Post reviews, verifySAFE verdict.
  11. Squash-merge PR safely, delete remote branch, and mark issue 'done'.
  12. Refresh local dev branch from origin/dev.
  13. Repeat until queue empty.
```

### Detailed Steps

### Step 5 & 6 — Implement & Verification (Error-Safe Gate)
The background agent must be **error-safe**:
- Execute `/implement` skill on the ticket.
- Verify code compilation and run target test files.
- Inspect error boundaries: verify that any API additions or logic paths have appropriate `try-catch` structures or error propagation to prevent future crashes.
- Do NOT drive-by refactor or restructure adjacent folders.

### Step 7 — Handling Failures & Decisions
If any step fails (e.g., tests still failing after 2 retries, git merge conflict, or ambiguous spec requirements):
- Do NOT proceed or silently fail-closed.
- Post a comment on the issue/PR detailing the failure.
- Notify the parent Orchestrator in the chat:
  - Subagent: `send_message` with detailed query and choice options.
  - Tmux: write failure details to `work/task-run/bg-implement-decision.json` and pause the run loop.
- Resume execution ONLY after receiving user approval / decision choice.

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

SSOT: `$AI_DEV_OS_HOME/skills/bg-implement/SKILL.md`
