---
name: setup-task-run
description: >
  Configure local AFK task-run for a project — agent choice (agy / Gemini),
  work/task-run/, docs/agents/task-run.md, optional cron poll. Runs in
  /setup-ads Phase 1.6 after setup-project-agents. Required before task-run-local.sh.
disable-model-invocation: true
---

# Setup Task Run — Local AFK

Invoked in **`/setup-ads` Phase 1.6** (after Phase 1.5 `setup-project-agents`, before grill).

Configures **local tmux** batch implementation: `task-run-local.sh`, `task-run-poll.sh`, bundled skills.

**User never reads AFK-TASK-RUN.md** — one question at a time with **A/B** at forks.

---

## When to run

| Condition | Action |
|-----------|--------|
| `/setup-ads` Phase 1.6 | Full setup (questions below) |
| `docs/agents/task-run.md` missing | Re-run Phase 1.6 |
| User changes agent or poll preference | Re-run with new flags |

---

## Phase 1.6 questions (one at a time)

### Q1 — Local AFK agent

```text
Which agent runs AFK tasks locally (tmux)?

A) agy — Antigravity / Gemini CLI (recommended)
B) grok — Grok Build CLI (legacy / compatibility)

I recommend agy (Antigravity / Gemini) as the default AFK runner.
```

Detect: `command -v agy` / `command -v grok`. Default to `agy` unless user specifies otherwise.
### Q2 — Auto-poll

```text
When new ready-for-agent tickets land on GitHub, should this machine auto-start AFK?

A) Yes — write cron.example (task-run-poll.sh every 15 min)
B) No — manual task-run-local.sh only

I recommend B until your first epic is published, then enable A if you want unattended starts.
```

---

## Run script (after Q1 + Q2)

From `project_root`:

```bash
$AI_DEV_OS_HOME/scripts/setup-task-run.sh . \
  --agent agy \
  --poll|--no-poll
```

Idempotent — safe to re-run.

---

## Writes

| Path | Purpose |
|------|---------|
| `ai-dev-os.yaml` | `task_run.agent`, `task_run.auto_poll` |
| `docs/agents/task-run.md` | Agent + commands for AFK skills |
| `work/task-run/` | Handoffs, logs, `cron.example` (if poll) |
| `docs/agents/task-run-systemd.md` | Optional systemd pointer |

---

## Verify (this machine)

```bash
which task-run-local task-run-poll agy gh tmux
task-run-local.sh --status --agent <chosen>
```

Warn (do not block setup) if agent CLIs missing — install before Start AFK.

`task-run-server` remains as a deprecated PATH alias for `task-run-local`.

---

## Bundled skills (MANIFEST.yaml)

Ensure present via `check-cli` / `install-cli.sh`:

- `task-run`
- `work-to-pr-v2`
- `issue-spec-review`
- `pr-readiness-check`
- `tdd`

---

## Handoff to Phase 7

After issues published, user picks Start AFK — run locally:

```bash
task-run-local.sh --agent <from task_run.agent> --epic <N>
# or if auto_poll:
task-run-poll.sh --agent <agent>
```

See `$AI_DEV_OS_HOME/docs/AFK-TASK-RUN.md` (agent only).
