# AFK Task Run — Local tmux

Autonomous implementation after human grill (`/grill-me` or `/grill-with-docs`) + GitHub issues published. **No questions during run.**

**Batch code runs locally via tmux** on the machine where you start AFK (Mac or Linux) — not a remote-only server workflow.

| Phase | Where | Who |
|-------|-------|-----|
| Grill + publish | Any machine (Antigravity / Gemini chat) | You + agent |
| Execute queue | **Local** — `task-run-local.sh` | tmux + **agy** (Gemini) |
| Merge PRs | GitHub via agent | **Squash-merge after gates** (agent) |

---

## Agent choice: agy (Antigravity / Gemini)

| Agent | CLI | Launch flags |
|-------|-----|--------------|
| **agy** (primary) | Antigravity / Gemini | `agy --print --dangerously-skip-permissions` |
| **grok** (legacy alias) | Alias to `agy` | Forwards to `agy` with notice |

Set default in project `ai-dev-os.yaml`:

```yaml
task_run:
  agent: agy
```

Or per run: `--agent agy`
Or env: `TASK_RUN_AGENT=agy`

Resolution order: `--agent` flag → `TASK_RUN_AGENT` → `ai-dev-os.local.yaml` → `ai-dev-os.yaml` → first CLI found on PATH.

---

## Prerequisites

1. **Per project:** `/setup-project-agents` — runs in `/setup-ads` Phase 1.5
2. **This machine:** `install-cli.sh` — `task-run-local`, `task-run-poll`, `gh`, `tmux`, **agy**
3. `gh` authenticated; `dev` branch on project repo
4. Child issues published with `ready-for-agent` + `## Blocked by`

---

## Start manually

```bash
cd /path/to/project

# Antigravity (agy) — all ready tickets:
task-run-local.sh --agent agy

# Or pass grok (gracefully aliases to agy):
# task-run-local.sh --agent grok
# One epic:
task-run-local.sh --agent agy --epic 42

# Resume after interruption:
task-run-local.sh --agent agy --continue
```

Creates tmux session `task-run-ready` or `task-run-epic-42`, auto-starts the agent.

### Monitor

```bash
task-run-local.sh --status    # health: none | healthy | stale
task-run-local.sh --attach
task-run-local.sh --stop      # kill tmux session
# logs: work/task-run/<slug>-<agent>.log
```

Stale = tmux exists but agy exited and log idle > `TASK_RUN_STALE_MINUTES` (default 45).

### Compatibility

`task-run-server.sh` is a **deprecated** alias that warns and forwards to `task-run-local.sh`. Prefer the local name in new docs and cron.

---

## Auto-start (cron / systemd)

When work is queued, `task-run-poll.sh` starts or **resumes** the local runner:

| Condition | Poll action |
|-----------|-------------|
| Healthy tmux + agent running | Skip |
| Stale session (agent exited) | Kill + restart |
| `ready-for-agent` > 0 | Start (`--continue` if prior run — state sync only) |
| Nothing queued | Skip |

### Cron (every 15 min)

```bash
*/15 * * * * cd /path/to/project && task-run-poll.sh --agent agy >> work/task-run/poll.log 2>&1
```

Dry run: `task-run-poll.sh --agent agy --dry-run`

### systemd timer

Templates in `$AI_DEV_OS_HOME/templates/systemd/` (optional).

---

## What task manager does

1. Fetch issues (`--ready` or epic children); state sync (legacy label repair)
2. Build graph from `## Blocked by` (`done` = **PR squash-merged** satisfies blocker)
3. Queue: unblocked + `ready-for-agent` only
4. **Strictly sequential — one task at a time** (no parallel worktrees)
5. Subagent per issue + full `work-to-pr-v2` loop
6. Per task: test + **one compact review pass** (requirement fit / bugs / critical risks / critical standards → explicit **SAFE**\|**BLOCKING**) → PR into `dev` → AI PR step **reuses persisted verdict** (no second diff analysis) → verify conflict-free + required CI/checks + AI review **SAFE** only (fail-closed: `NONE`/`SKIPPED`/`UNKNOWN`/`BLOCKING` stop) → **squash-merge safely** → **mark `done` only after merge** → **refresh local `dev` from `origin/dev`** → select next task
7. **Stop the queue** on any unsafe merge or failure
8. **Never merge `dev` → `main`**
9. Loop until queue empty or stopped

Skill: `$AI_DEV_OS_HOME/skills/task-run/SKILL.md`

---

## Issue labels

```
ready-for-agent → in-progress → done
                      ↓
                  needs-info
```

`done` = PR **squash-merged** into `dev`. Dependents unblock only after merge.

---

## Install (this machine)

```bash
cd ~/ai-development-system && git pull
./scripts/install-cli.sh
source ~/.bashrc   # or ~/.zshrc
which task-run-local task-run-poll agy gh tmux
```

---

## References

| Skill | Role |
|-------|------|
| `/grill-me` | New project requirements |
| `/grill-with-docs` | Existing project |
| `/task-run` | Task manager (invoked by agy in local tmux) |
| `/work-to-pr-v2` | Per-issue PR + safe merge flow |
