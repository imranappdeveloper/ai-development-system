---
name: ads
description: >
  ADS session preflight on bound projects — blocking integration checks, live MCP
  survey probe (warn), observe watch, and context-aware handoff to planning or
  coding. Use when user runs /ads, ads, start session, preflight, or needs to
  confirm AI Dev OS is ready before work. Not for kickoff (/setup-ads) or Ubuntu AFK.
---

# ADS — Session Preflight

**Bound project ritual** before planning, bugs, or direct coding. Lighter than `/setup-ads` kickoff.

| Not this | Use instead |
|----------|-------------|
| Greenfield/brownfield kickoff | `/setup-ads` |
| Ubuntu `task-run` / AFK server | Server telemetry via `task-run` (exempt) |
| Full integration audit | `check-integration` |

**SSOT:** `work/requirement-lock.md` (REQ-LOCK-002) when present.

---

## Phase 0 — Confirm project root

```bash
pwd   # must contain AGENTS.md + ai-dev-os.yaml
```

If unbound → tell user to run `ai-new .` then `/setup-ads`. **Stop.**

---

## Phase 1 — Blocking preflight (script)

From project root:

```bash
ads-preflight.sh --json
```

Or: `$AI_DEV_OS_HOME/scripts/ads-preflight.sh --json`

| Result | Action |
|--------|--------|
| `"status": "ok"` | Continue Phase 2 |
| `"status": "fail"` | **Stop.** Show failing `checks[]` with fix messages. Do not proceed. |

Blocking items (script-enforced): `check-cli`, `ai-paths`, `AGENTS.md`, `ai-dev-os.yaml`, all five `docs/agents/*.md` files.

---

## Phase 2 — MCP survey live probe (warn-only)

Read `local_survey` from Phase 1 JSON.

| `local_survey.state` | Action |
|----------------------|--------|
| `disabled` | Skip probe — cloud-only OK |
| `ready`, `enabled-unreachable`, `enabled-no-ollama` | Run live probe |

**Live probe** (gated list only — no free-roam):

1. `setup-local-survey.sh --status .` for context
2. Call MCP tool **`survey`** (`codebase-survey`) with existing files only:
   - `AGENTS.md`
   - `CONTEXT.md` (skip if missing)
   - `ai-dev-os.yaml`
3. If `ok: false` or `fallback_recommended: true` → **warn** (do not block):
   - `ollama serve && ollama pull <model>`
   - `setup-local-survey.sh .`
   - Planning will use cloud explore on same gated lists

Ref: `$AI_DEV_OS_HOME/docs/LOCAL-SURVEY.md`

---

## Phase 2b — Graphify / screen resolver (warn-only)

Read `graphify` from Phase 1 JSON.

| `graphify.state` | Action |
|------------------|--------|
| `ready` | OK — `/resolve-screen` and Graphify MCP can query `graphify-out/graph.json` |
| `missing-graph`, `cli-missing` | **Warn** (do not block): run `setup-graphify.sh . --build`. Aliases in `work/ui-aliases.yaml` still work |

On UI tasks after preflight: load `$AI_DEV_OS_HOME/skills/resolve-screen/SKILL.md` when user mentions screens or visible UI text.

---

## Phase 3 — Observe telemetry + watch

On preflight pass:

```bash
observe.sh watch --interval 60   # background terminal; auto run-start if no session
```

If no watch yet and you need a session before other work: `observe-event.sh run-start --skill ads` (skip when `.current-run` already active).

- **One run per Mac session** — do not `run-start` again when switching to `/grill-me`, `/plan-to-issue-v2`, `/tdd`, etc.
- **`run-end`** when user says `Done.` or hands off to AFK (`task-run-server.sh`):

```bash
observe-event.sh run-end --status ok   # or fail
```

Ref: `$AI_DEV_OS_HOME/skills/observe/SKILL.md`

---

## Phase 4 — Readiness card (≤10 lines)

```text
ADS preflight — <project>

Blocking: all passed | N failed (see above)
MCP survey: ready | warn — <reason> | disabled (cloud OK)
Observe: RUN-<id> — watch 60s (background)
Warnings: <count> or none

Next: <inferred skill> | pick: grill / plan / bug / Start coding
```

---

## Phase 5 — Context-aware handoff

| User intent in message | Continue into |
|------------------------|---------------|
| plan, feature, grill, MVP | Resolve `grill`; recommend `/grill-with-docs` explicitly |
| publish spec or tickets | Resolve `spec` or `tickets`; recommend `/to-spec` or `/to-tickets` explicitly |
| `Bug Fix:`, `bug:`, broken/failing | `/triage` → `/diagnose` |
| implement, fix, build, Start coding | Resolve `implement`; after authorization recommend `/implement` explicitly |
| `/ads` only (no intent) | Ask once: grill, plan, bug fix, or Start coding |

Classify by execution shape. Direct work uses **Start coding** → explicit `/implement`. Planned work uses explicit `/to-spec` → `/to-tickets`. Independently executable tickets may then enter ADS **Start AFK** execution. Missing Matt capabilities stop the stage with install guidance; never silently use a legacy engineering duplicate.

---

## Nudge (other chats — AGENTS.md rule)

If user starts planning/coding on a bound project **without** `/ads` or `/setup-ads`:

1. Suggest `/ads` **once** per chat
2. If declined, continue without blocking

---

## Never

- Replace `/setup-ads` kickoff
- Block on MCP survey failure (warn only)
- Free-roam survey or codebase reads during probe
- Auto-run `sync-project` on every `/ads`
- Start a new observe run per skill switch
- Omit OS status footer

## References

| Doc | Path |
|-----|------|
| Requirement lock | `work/requirement-lock.md` |
| Local survey | `$AI_DEV_OS_HOME/docs/LOCAL-SURVEY.md` |
| User flow | `$AI_DEV_OS_HOME/docs/USER-FLOW.md` |
| Observe | `$AI_DEV_OS_HOME/skills/observe/SKILL.md` |
| CLI | `$AI_DEV_OS_HOME/scripts/ads-preflight.sh` |
