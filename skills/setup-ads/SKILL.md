---
name: setup-ads
description: >
  Set up AI Development OS on a project — runs ai-new, then grill session
  (new: /grill-me for requirements; existing: /grill-with-docs for codebase).
  Use when user runs /setup-ads, says "setup ads", "setup project", "bind OS",
  "new project setup", "existing project setup", or starts greenfield/brownfield kickoff.
---

# Setup ADS — AI Development System Project Binding

Bind **AI Development OS** to a project folder, align with the user via grilling, write `CONTEXT.md` + OS files, then choose the lightest planning and execution path justified by the work.

**User never reads playbooks or spec files.** One question at a time with **A/B/C options** at forks. One coherent task or bug: **Start coding** → explicit `/implement`. Multi-task batch: **Start AFK** → retained ADS `/task-run`. End every reply with OS status footer — `$AI_DEV_OS_HOME/docs/OS-STATUS-FOOTER.md`.

**User interaction SSOT:** `$AI_DEV_OS_HOME/docs/USER-FLOW.md`  
**Requirement check:** `$AI_DEV_OS_HOME/docs/REQUIREMENT-CHECK.md`  
**Engineering skills:** pinned `mattpocock/skills`. **ADS utilities and compatibility:** `$AI_DEV_OS_HOME/skills/`. Resolve stages through `resolve-skill-capability.sh`.

---

## Phase 0 — CLI check + requirement discipline

Before every user message in this session: apply **`$AI_DEV_OS_HOME/docs/REQUIREMENT-CHECK.md`** (restate → context → impact → use cases → edge cases → confirm if unclear).

## Phase 0b — CLI check (required before anything else)

Run:

```bash
check-cli
```

Or: `$AI_DEV_OS_HOME/scripts/check-cli.sh`

| Check | Pass | Fail |
|-------|------|------|
| `AI_DEV_OS_HOME` | set + directory exists | — |
| `ai-new` | on PATH or under OS scripts | **stop** |
| `ai-paths` | on PATH or under OS scripts | **stop** |
| `setup-ads` skill | `$AI_DEV_OS_HOME/skills/setup-ads/SKILL.md` | **stop** |
| Matt setup capability | `resolve-skill-capability.sh setup` | **stop** and show install guidance if missing |
| `setup-task-run` | `$AI_DEV_OS_HOME/skills/setup-task-run/SKILL.md` | **stop** |
| `task-run` | `$AI_DEV_OS_HOME/skills/task-run/SKILL.md` | **stop** |
| `sync-project` | `$AI_DEV_OS_HOME/skills/sync-project/SKILL.md` | warn if missing |

**If check fails — do not proceed.** Tell user exactly:

```text
AI Dev OS CLI is not installed on this machine.

Run once:
  cd <AI_DEV_OS_HOME or ~/ai-development-system>
  ./scripts/install-cli.sh
  source ~/.zshrc    # Mac
  source ~/.bashrc   # Ubuntu

Then: check-cli && ai-paths check
```

Only continue Phase 1 after `check-cli` exits 0 (or user confirms install completed and re-run check).

Then: `ai-paths check` for project paths; `project_root` = cwd or user path.

---

## Phase 1 — Scaffold (`ai-new`)

Run from `project_root`:

```bash
ai-new
```

Or: `$AI_DEV_OS_HOME/scripts/new-project.sh .`

Idempotent — creates only missing: `AGENTS.md`, `ai-dev-os.yaml`, `work/`, `docs/`, git if needed.

Also runs **graphify setup** (via `setup-graphify.sh`):

| Step | When |
|------|------|
| `git init` | No `.git` yet and `git` on PATH |
| graphify CLI | Install via `uv tool` or `pip` if missing |
| post-commit hook | `graphify hook install` when git repo exists |
| Initial graph build | Existing codebase with app code, no `graphify-out/graph.json` yet (`--no-viz`) |
| **Verify graph.json** | After build, `graphify-out/graph.json` must exist — required for Graphify MCP + `/resolve-screen` |

Greenfield empty folders skip the initial build; the hook updates the graph after commits.

If verify fails: `setup-graphify.sh . --build` (warn user — screen resolver degraded until graph exists).

Also scaffolds `work/ui-aliases.yaml` (screen nickname cache).

Manual re-run: `$AI_DEV_OS_HOME/scripts/setup-graphify.sh . [--build|--skip-build]`

Then optionally: `ai-paths sync`

**Do not overwrite** existing `AGENTS.md` or user code.

---

## Phase 1.5 — Project agent config (`/setup-matt-pocock-skills`)

**Required** before `/to-spec`, `/to-tickets`, `/implement`, or `/task-run`.

Run `resolve-skill-capability.sh setup`. If available, tell the user: **Next: run `/setup-matt-pocock-skills`**. Resume setup after that explicit command completes.

| Project state | Action |
|---------------|--------|
| No `docs/agents/issue-tracker.md` | Explicit `/setup-matt-pocock-skills` |
| `docs/agents/` exists and matches current tracker/domain layout | Continue; rerun setup only when configuration changes |

**Team default (GitHub remote):** propose GitHub + default triage labels (`ready-for-agent`, `in-progress`, `done`, `needs-info`; optional legacy `pr-open`). Confirm with **A/B/C** — one section at a time per the skill (tracker → labels → domain → engineering standards).

**Writes:**

- `docs/agents/issue-tracker.md`, `triage-labels.md`, `domain.md`, `engineering-standards.md`
- `## Agent skills` block in `AGENTS.md` (merge with existing ADS blocks — do not wipe OS sections)

**Stop** Phase 3+ if `docs/agents/` incomplete and user has not completed setup.

Create GitHub labels if missing (`ready-for-agent`, `in-progress`, `done`, `needs-info`). Optional legacy: `pr-open`.

---

## Phase 1.6 — Local AFK (`/setup-task-run`)

**Required** before `task-run-local.sh` / Phase 7 Start AFK.

Load: `$AI_DEV_OS_HOME/skills/setup-task-run/SKILL.md`

`ai-new` already ran `setup-task-run.sh` with defaults. **Confirm** with user:

| # | Question | Options |
|---|----------|---------|
| Q1 | Local AFK agent | A) grok B) agy |
| Q2 | Auto-poll new tickets | A) yes (`cron.example`) B) manual only |

Then run:

```bash
$AI_DEV_OS_HOME/scripts/setup-task-run.sh . --agent grok|agy --poll|--no-poll
```

**Writes:** `docs/agents/task-run.md`, `work/task-run/`, `ai-dev-os.yaml` → `task_run`

**Skills bundled:** `task-run`, `work-to-pr-v2`, `tdd`, `issue-spec-review`, `pr-readiness-check`

Stop Phase 3+ if `docs/agents/task-run.md` missing and user has not completed Q1–Q2.

---

## Phase 2 — Detect mode

| Mode | Signal |
|------|--------|
| **new** | Empty/greenfield repo, or user says "new project", "greenfield", "from scratch" |
| **existing** | App code present (e.g. `src/`, `models/`, `__manifest__.py`, `package.json`), or user says "existing project", "brownfield", "adopt OS" |

If unclear, ask **one** question:

```text
Is this a brand-new project or an existing codebase we're adding ADS to?
```

---

## Phase 3A — New project → `/grill-me`

Load skill: `grill-me` (`$AI_DEV_OS_HOME/skills/grill-me/SKILL.md`).

**Goal:** Shared understanding of **product** — problem, features, flows, use cases, requirements, assumptions. **Not** standard engineering practices (agent applies those silently later).

### Grill rules

| Rule | Detail |
|------|--------|
| One question at a time | Wait for answer |
| Your recommendation | End each question: "I recommend X because …" |
| No jargon | Plain language; no playbook/gate IDs |
| Write as you go | Update `CONTEXT.md` (glossary only) after each resolved term |
| Defer unknowns | `docs/OPEN-QUESTIONS.md` |
| Skip standard practices | Do NOT grill on TDD, folder structure, CI, clean architecture unless user raises them |

### New-project question script (order; skip if answered)

| # | Topic | Example |
|---|-------|---------|
| Q1 | **Problem** | Who has this pain and what happens today without your product? |
| Q2 | **Primary users** | Who uses it daily — operators, customers, admins? |
| Q3 | **Core use cases** | Name 2–3 things a user must accomplish in v1 (verbs + outcomes) |
| Q4 | **Main flows** | Walk the happy path for the most important use case — steps in plain English |
| Q5 | **MVP scope** | What is in v1 vs explicitly out? |
| Q6 | **Platforms** | Web, mobile, API, desktop? *Recommend one MVP surface.* |
| Q7 | **Integrations** | External systems (payment, email, ERP, …) or standalone? |
| Q8 | **Constraints** | Hard must-haves (stack, locale, compliance) or "no preference"? |
| Q9 | **Success** | One measurable outcome that means v1 worked |
| Q10 | **Domain language** | Name 3–5 terms we must use consistently (lock glossary) |
| Q11 | **Assumptions** | What are we assuming that might be wrong? |
| Q12 | **Open risks** | What we're least sure about → `OPEN-QUESTIONS.md` |

Stop when Q1–Q10 resolved or deferred. Write `work/kickoff/WR-001.md` summary (optional).

---

## Phase 3B — Existing project → `/grill-with-docs`

Load skill: `grill-with-docs` (`$AI_DEV_OS_HOME/skills/grill-with-docs/SKILL.md`).

**Goal:** Understand **current** codebase + docs; align on goals; clear assumptions; create/update all OS files.

### Before grilling

1. Explore repo structure (read key entry points, manifests, README)
2. Read `CONTEXT.md` if present; else create when first term resolves
3. Read `docs/adr/` if present
4. Note stack (e.g. Odoo module, Django app) in CONTEXT one-liner — not implementation detail in glossary

### Grill emphasis (existing)

| # | Topic | Example |
|---|-------|---------|
| Q1 | **Goal here** | What do you want to achieve on this codebase right now? |
| Q2 | **Module scope** | Which part of the repo is in scope (e.g. auction addon only)? |
| Q3 | **Current behavior** | How does the main flow work today — confirm against code |
| Q4 | **Pain / gap** | What's broken, missing, or must change? |
| Q5 | **Constraints** | Stack, Odoo version, APIs we must not break |
| Q6 | **Terms** | Domain words this repo uses — align glossary with code |
| Q7 | **Assumptions** | What might we be wrong about? |
| Q8 | **Deferred** | What to park in `OPEN-QUESTIONS.md`? |

Cross-reference code during grill (grill-with-docs rule). Challenge glossary conflicts.

Ensure OS files exist after grill:

- `CONTEXT.md` (updated)
- `docs/OPEN-QUESTIONS.md` (if needed)
- `ai-dev-os.yaml` / `AGENTS.md` (from ai-new; paths via env)
- `work/kickoff/WR-001.md` (grill summary)

---

## Phase 4 — Alignment summary (both modes)

Present **≤8 lines**:

```text
┌─────────────────────────────────────────────┐
│ SETUP ADS — alignment summary               │
├─────────────────────────────────────────────┤
│ Mode:      new | existing                   │
│ Problem:   …                                │
│ Scope:     …                                │
│ Use cases: …                                │
│ MVP:       …                                │
│ Glossary:  … (3–5 terms)                    │
│ Assumptions cleared: …                      │
│ Open:      … or none                        │
├─────────────────────────────────────────────┤
│ AFK:       grok | agy, poll yes | no        │
│ Files: CONTEXT.md, work/kickoff/, docs/     │
│ Reply: yes  |  revise: <one correction>     │
└─────────────────────────────────────────────┘
```

On **`yes`** → Phase 5. On **`revise:`** → update docs, re-show summary once.

---

## Phase 5 — Choose planning depth

After alignment, assess whether full planning is useful.

Use the **lean direct path** when the next change is one clear task with a few related files and no unresolved product or architecture decision:

```text
requirement check → targeted inspection → short plan → Start coding → /implement → done
```

Do not create intake, discovery, PRD, issue, or requirement-lock artifacts for that path.

When a durable specification is justified, resolve `spec` and recommend `/to-spec` explicitly. For multiple implementation slices, resolve `tickets` and recommend `/to-tickets` explicitly. **Only interrupt user** at a real fork; use **A/B/C + recommendation**.

Do **not** ask Approve intake / frame / plan.

---

## Phase 6 — Choose execution lane

After the requirement check and any justified planning artifacts, classify the work:

| Shape | Action |
|-------|--------|
| One coherent task, few related files, no useful parallelism | Short plan → **Start coding** → explicit `/implement`; no lock doc required |
| Independently executable tasks or multiple PRs (sequential AFK) | Explicit `/to-spec` if needed → explicit `/to-tickets` → batch overview → **Start AFK** |

Do not publish issues solely to satisfy process. For the batch lane, show:

```text
<Feature> — agreed changes:

Settings → add notification toggle (default OFF, saves on change)
…

Tasks (epic draft):
1. … — blocked by: none
2. … — blocked by: #1

A) Publish and Start AFK (configured agent, local tmux)
B) Change the batch or execution agent
C) Not yet — change something
```

| **A** | Publish issues and start `task-run-local.sh` with the configured agent |
| **B** | Adjust tasks or choose grok/agy; show overview again |
| **C — scope change** | Re-grill affected screens; show overview again |

User never reads ticket bodies or internal planning artifacts unless they ask. Use explicit `/to-tickets`; do not silently run legacy decomposition.

---

## Phase 7 — Start AFK (local tmux)

When user picks **A** in the batch overview — **do not implement in this chat**.

1. On this machine, from `project_root`:

```bash
task-run-local.sh --agent grok --epic <N>   # Grok Build
task-run-local.sh --agent agy --epic <N>    # Antigravity (agy)
# or all ready tickets:
task-run-local.sh --agent agy
# auto-poll when new tickets land:
task-run-poll.sh --agent agy
```

2. Script starts **tmux** + agent — processes unblocked `ready-for-agent` issues **one at a time** via `/task-run --local`
3. Per task: one compact review (SAFE|BLOCKING) → PR to `dev` → gates (conflict-free + required checks + **reused** AI verdict **SAFE** only; fail-closed on NONE/SKIPPED/UNKNOWN/BLOCKING) → **squash-merge** → mark `done` only after merge → refresh local `dev` from `origin/dev` → next. **Stop** on unsafe merge. **Never merge `dev` → `main`.**

Attach: `task-run-local.sh --attach` | Status: `task-run-local.sh --status`

`task-run-server.sh` is a **deprecated** alias for `task-run-local.sh`.

For one coherent task or bug, remain in the current chat and implement after **Start coding**; no GitHub queue is required.

Reference `$AI_DEV_OS_HOME/docs/AFK-TASK-RUN.md` + `USER-FLOW.md`.

---

## Never

- Skip `ai-new` / path check
- Grill on standard practices (lint rules, TDD ceremony, repo layout) unless user asks
- Dump playbooks or `work/` specs on user
- Ask Approve intake / frame / plan / decompose
- Implement multi-task batches in setup-ads chat (use `task-run-local.sh` — never `--execute`)
- Implement without **Start AFK** (batch) or **Start coding** (one coherent task/bug)
- Self-approve gates (record internally when user picks options or Start AFK/coding)
- Omit OS status footer (last line)

## References (agent only)

| Doc | Path |
|-----|------|
| User flow | `$AI_DEV_OS_HOME/docs/USER-FLOW.md` |
| Kickoff | `$AI_DEV_OS_HOME/docs/PROJECT-KICKOFF.md` |
| Multi-machine | `$AI_DEV_OS_HOME/docs/MULTI-MACHINE.md` |
| Bug fix | `$AI_DEV_OS_HOME/docs/BUG-FIX.md` |
| Footer | `$AI_DEV_OS_HOME/docs/OS-STATUS-FOOTER.md` |
