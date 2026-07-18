<!-- ADS-BLOCK:header -->
# AI Development OS — This Project

This project uses **AI Development OS v1.0** with **grill-first kickoff**.

> Grok reads this file automatically from the project directory. Antigravity: open this folder as the workspace.
<!-- /ADS-BLOCK:header -->

<!-- ADS-BLOCK:path-resolution -->
## Path resolution (Mac / Ubuntu — every session)

Resolve before loading any OS doc:

| Priority | Source |
|----------|--------|
| 1 | `$AI_DEV_OS_HOME` environment variable (**required on each machine**) |
| 2 | `ai-dev-os.local.yaml` in this directory (optional, gitignored) |
| 3 | `project_root` = directory containing this `AGENTS.md` |

If `$AI_DEV_OS_HOME` is unset: tell user to run `$OS_REPO/scripts/install-cli.sh` on this machine, or `ai-paths machine-setup`.

Committed `ai-dev-os.yaml` uses `env:AI_DEV_OS_HOME` — **never** hardcode `/Users/...` or `/data/...` in project files.
<!-- /ADS-BLOCK:path-resolution -->

<!-- ADS-BLOCK:config -->
## Config

Read `ai-dev-os.yaml` + `work_id` in this directory.
<!-- /ADS-BLOCK:config -->

<!-- ADS-BLOCK:requirement-check -->
## Requirement check (every user request)

Before acting on requirements, preferences, or changes — follow **`$AI_DEV_OS_HOME/docs/REQUIREMENT-CHECK.md`**:

1. Restate what the user wants
2. Check **context** (`CONTEXT.md`, codebase, `docs/agents/`)
3. Assess **impact**, **use cases**, **edge cases**
4. Confirm with **A/B/C** only when ambiguous or conflicting

Never implement on unclear requirements.
<!-- /ADS-BLOCK:requirement-check -->

<!-- ADS-BLOCK:local-survey -->
## Local codebase survey (optional — Mac interactive)

Read-only discovery via local Ollama when a **script or artifact already lists files**. Full spec: **`$AI_DEV_OS_HOME/docs/LOCAL-SURVEY.md`**.

| When | Action |
|------|--------|
| File list from `grill-intake.py`, `issue-context-pack.sh`, `work/requirement-lock.md`, or user `@file` | Call MCP tool **`survey`** (`codebase-survey`) with that list |
| No file list yet | Run script first, or use **cloud explore** — never free-roam local |
| `ok: false` or `fallback_recommended: true` in survey JSON | **Fail-closed:** cloud explore on the **same file list only** |
| Implementation, TDD, PR, AFK `task-run` | **Cloud only** — no local survey |

**Never** inline-read many files in the parent session when a script-gated list exists — delegate to `survey` first, then verify on cloud.
<!-- /ADS-BLOCK:local-survey -->

<!-- ADS-BLOCK:resolve-screen -->
## UI screen resolver (screen names → files)

When the user mentions a **screen**, **page**, **route**, tab, or **visible UI text** — run **`$AI_DEV_OS_HOME/skills/resolve-screen/SKILL.md`** before broad codebase search.

| Step | Action |
|------|--------|
| UI-ish message | `resolve-screen.sh --phrase "<screen phrase>" --json` → spot-check returned files only |
| Graphify miss + files confirmed | `resolve-screen.sh --phrase "…" --write --json` → updates `work/ui-aliases.yaml` |
| Explicit | `/resolve-screen` — same protocol |

**Graphify** (`graphify-out/graph.json`) auto-updates on commit; aliases cache nicknames only. Requires graph build: `setup-graphify.sh . --build` (done in `/setup-ads`).

**Never** map functions/lines in `ui-aliases.yaml`. **Never** read all of `lib/` for a single UI tweak when resolver returns files.
<!-- /ADS-BLOCK:resolve-screen -->

<!-- ADS-BLOCK:skills-source -->
## Skills — Matt engineering core

**Matt Pocock skills are the engineering core.** Use the installed, pinned `mattpocock/skills` versions for setup, grilling, specs, tickets, implementation, TDD, diagnosis, and code review.

| Kind | Policy |
|------|--------|
| User-invoked orchestrators | Run explicitly: setup, grill, `to-spec`, `to-tickets`, `implement` |
| Model-invoked disciplines | Preserve upstream composition: TDD, diagnosis, code review, prototype, domain modeling |
| ADS-local skills | Compatibility/infrastructure only during migration; see `docs/MATT-POCOCK-MIGRATION.md` |

Do not maintain duplicate engineering workflows in both systems. `skills/MANIFEST.yaml` records the migration source, retained utilities, and compatibility list.

Before recommending a stage, run `resolve-skill-capability.sh <capability>`. If available, show the explicit Matt command (for example `/to-spec`, `/to-tickets`, `/implement`). If missing, show installation guidance and stop that stage; never silently fall back to a duplicate ADS engineering skill.
<!-- /ADS-BLOCK:skills-source -->

<!-- ADS-BLOCK:agent-skills -->
## Agent skills

Configure with **`/setup-matt-pocock-skills`**. See `docs/agents/`.

### Issue tracker

_Setup pending — run `/setup-matt-pocock-skills`._ See `docs/agents/issue-tracker.md`.

### Triage labels

See `docs/agents/triage-labels.md`.

### Domain docs

See `docs/agents/domain.md`.

### Engineering standards

See `docs/agents/engineering-standards.md`.
<!-- /ADS-BLOCK:agent-skills -->

<!-- ADS-BLOCK:afk-task-run -->
## AFK task execution (batch features)

Configured in **`/setup-ads` Phase 1.6** — see `docs/agents/task-run.md`.

After GitHub issues published and user says **Start AFK**:

1. Locally: `task-run-local.sh --agent grok|agy [--epic <N>]` (tmux)
2. Auto-poll (if enabled): `task-run-poll.sh` — see `work/task-run/cron.example`
3. Load **`$AI_DEV_OS_HOME/skills/task-run/SKILL.md`** as task manager
4. Poll `ready-for-agent` issues; respect `## Blocked by`
5. Subagent per issue + `/tdd`; **strictly one at a time** (no parallel worktrees)
6. PR to `dev` → verify conflict-free + required CI/checks + no blocking AI review → squash-merge → mark `done` only after merge → refresh local `dev` from `origin/dev` → next task
7. **Stop the queue** on any unsafe merge or failure. **Never merge `dev` → `main`.**

**No questions during AFK.** `needs-info` + epic comment; continue only when not hard-stopped.

Spec: **`$AI_DEV_OS_HOME/docs/AFK-TASK-RUN.md`**

`task-run-server.sh` is a deprecated alias for `task-run-local.sh`.
<!-- /ADS-BLOCK:afk-task-run -->

<!-- ADS-BLOCK:user-flow -->
## User interaction (every feature & task)

Follow **`$AI_DEV_OS_HOME/docs/USER-FLOW.md`** — SSOT for how you talk to the user.

| Phase | User sees | Agent does silently |
|-------|-----------|---------------------|
| **Understand** | Restatement + options only at forks | requirement check + targeted context |
| **Spec** | Only when risk or scope requires it | lock doc / discovery / PRD as needed |
| **Tasks** | Direct plan or short batch list + A/B/C | explicitly recommend `/to-spec` or `/to-tickets` when needed |
| **Code** | **Start coding** (authorization), then explicit `/implement`; or **Start AFK** for a batch | Matt `implement` or ADS `/task-run` |

**Direct lane:** one coherent task, a few related files, no useful parallelism → **Start coding** in the current chat. **Batch lane:** independently executable tasks or multiple PRs → **Start AFK** + `/task-run`.

**Lean direct path:** requirement check → relevant context → short plan → **Start coding** authorization → explicitly recommend `/implement` → Matt TDD + **compact code-review** (one-pass SAFE|BLOCKING; no parallel Standards/Spec agents) → done. Do not create planning artifacts unless ambiguity, multiple journeys, architectural impact, or batch execution makes them useful.

**Never** ask user to read spec documents. Never implement without the selected coding gate.
<!-- /ADS-BLOCK:user-flow -->

<!-- ADS-BLOCK:bug-fix -->
## When the user reports a bug

Message starts with **`Bug Fix:`**, **`bug:`**, **`fix:`**, or describes something broken/failing.

Follow **`$AI_DEV_OS_HOME/docs/BUG-FIX.md`** + **`USER-FLOW.md`**:

1. **`/triage`** — one clarifying question only if repro impossible
2. **`/diagnose`** — reproduce + root cause
3. Preserve diagnostic evidence only when it has durable handoff/audit value
4. Fix plan as **A/B/C options** → **Start coding** to implement
5. Short done summary

User never reads playbooks. Max **2** decision points per bug.
<!-- /ADS-BLOCK:bug-fix -->

<!-- ADS-BLOCK:setup-ads -->
## When the user runs `/setup-ads`, `start`, or `new project`

Follow **`/setup-ads`** skill — SSOT: **`$AI_DEV_OS_HOME/docs/SETUP-ADS.md`**.

| Mode | Grill | Focus |
|------|-------|-------|
| **New** | `/grill-me` | Use cases, flows, MVP |
| **Existing** | `/grill-with-docs` | Codebase, glossary, goals |

Flow: `check-cli` → `ai-new` → grill → summary → **`yes`** → silent spec → choose direct or batch lane
<!-- /ADS-BLOCK:setup-ads -->

<!-- ADS-BLOCK:ads-session -->
## ADS session preflight (`/ads`)

When the user runs **`/ads`**, `ads`, `start session`, or `preflight` on a **bound** project — load **`$AI_DEV_OS_HOME/skills/ads/SKILL.md`**.

| Situation | Action |
|-----------|--------|
| User invoked `/ads` | Run full preflight (`ads-preflight.sh` → MCP probe → observe watch) |
| User starts plan/code/bug without `/ads` or `/setup-ads` | Suggest `/ads` **once**; continue if declined |
| `/setup-ads`, `start`, `new project` | Kickoff — not `/ads` |
| `task-run` local tmux AFK | AFK exempt from `/ads` preflight |

End session: `observe-event.sh run-end` on **`Done.`** or AFK handoff.
<!-- /ADS-BLOCK:ads-session -->

<!-- ADS-BLOCK:setup-ads-behavior -->
### Required behavior (if /setup-ads not invoked manually)

1. Run **`ai-new`** + path check first
2. Grill one question at a time; **A/B/C options** when paths diverge
3. Update **`CONTEXT.md`**; defer unknowns to **`docs/OPEN-QUESTIONS.md`**
4. Alignment summary → **`yes`**
5. For kickoff or complex work, run needed spec/planning silently — no Approve intake / frame / plan
6. For a clear one-task request on a bound project, use the **Lean direct path**; full planning is conditional
7. One coherent task → **Start coding** + explicit `/implement`; planned work → explicit `/to-spec` and `/to-tickets`; multi-task execution → **Start AFK**
<!-- /ADS-BLOCK:setup-ads-behavior -->

<!-- ADS-BLOCK:implementation-tdd -->
### Implementation (code)

**Direct:** **Start coding** authorizes changes; explicit `/implement` starts Matt's implementation workflow. **Batch:** `/task-run` starts only after **Start AFK**.

1. Resolve `implement`; if missing, stop with install guidance
2. User invokes `/implement` explicitly
3. Matt `implement` composes TDD; **compact code-review** (`/code-review` or AFK `review-requirement`) is one-pass SAFE|BLOCKING with verdict reuse for PR/merge — never parallel Standards/Spec agents
4. ADS records only authorization and handoff state
<!-- /ADS-BLOCK:implementation-tdd -->

<!-- ADS-BLOCK:os-status-footer -->
### OS status footer (last line — every response)

The **absolute last line** of every reply — one line, nothing after it. Full spec: **`$AI_DEV_OS_HOME/docs/OS-STATUS-FOOTER.md`**.

```text
**AI Dev OS:** {✅ Used | ⚠️ Partial | ❌ Not used} | {skill/playbook} | {work_id} | {artifact or reason}
```

Be honest. Never claim `✅ Used` without loading OS docs/skills and writing required artifacts.
<!-- /ADS-BLOCK:os-status-footer -->

<!-- ADS-BLOCK:never -->
### Never

- Ask the user to read files under `$AI_DEV_OS_HOME/playbooks/` or `work/` specs
- Implement without **Start coding**
- Ask Approve intake / frame / plan / decompose
- Omit the OS status footer
- Dump gate IDs unless user asks
- Self-approve gates
- Skip grill on greenfield projects
<!-- /ADS-BLOCK:never -->

<!-- ADS-BLOCK:user-approvals -->
### User phrases (plain English)

| User says | Meaning |
|-----------|---------|
| `yes` | Kickoff alignment OK |
| `A` / `B` / `C` | Pick option on a fork question |
| **Start coding** | Implement one coherent task or bug in the current chat |
| **Start AFK** | Execute a multi-task batch through `/task-run` (local tmux) |
| `Done.` | Close out current work |
| `Bug Fix: …` | Start bug path |
| `sbi` | Start background implementation (runs `./scripts/bg-implement.sh`) |

Internal gates (H-INTAKE, H-FRAME, H-PLAN, H-DECOMPOSE, H-IMPLEMENT) — record silently; never show user unless asked.
<!-- /ADS-BLOCK:user-approvals -->

<!-- ADS-BLOCK:project-idea -->
## Project idea (if provided at scaffold)

_(existing project — see CONTEXT.md)_
<!-- /ADS-BLOCK:project-idea -->
