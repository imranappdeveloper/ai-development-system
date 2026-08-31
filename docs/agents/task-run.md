# Local AFK — task-run

Configured by **`/setup-ads` Phase 1.6** (`setup-task-run.sh`).

## Agent

| Field | Value |
|-------|-------|
| Runtime | Antigravity / Gemini (`agy`) |
| Config | `ai-dev-os.yaml` → `task_run.agent` |
| Auto-poll | `false` |
| Mode | Local tmux, sequential, squash-merge, done after merge |

## Commands (this machine)

```bash
cd /Users/imran/Documents/projects/ai-development-system

# Start now — all ready-for-agent tickets:
task-run-local.sh --agent agy

# One epic:
task-run-local.sh --agent agy --epic <N>

# Resume after interruption (optional):
task-run-local.sh --agent agy --continue

# Status / attach:
task-run-local.sh --status
task-run-local.sh --attach
```

`task-run-server.sh` is a deprecated alias for `task-run-local.sh`.

## Auto-poll

When `task_run.auto_poll: true`, install cron from `work/task-run/cron.example`.

```bash
task-run-poll.sh --agent agy --dry-run
```

## Skills (load from $AI_DEV_OS_HOME/skills/)

| Skill | Role |
|-------|------|
| `task-run` | Task manager loop (sequential) |
| `work-to-pr-v2` | Per-issue PR + safe merge + done after merge |
| `tdd` | Subagent implementation |
| `issue-spec-review` | Preflight |
| `pr-readiness-check` | Before PR |

## Labels

Issues must use `ready-for-agent` and `## Blocked by` per `docs/agents/triage-labels.md`.
`done` = squash-merged into `dev`.

Full guide: `$AI_DEV_OS_HOME/docs/AFK-TASK-RUN.md`
