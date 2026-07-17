# AI Development OS v1.1

A vendor-agnostic **AI Development Operating System** — workflows, playbooks, human gates, templates, and standards for structured AI-assisted software delivery.

**Migration target:** [Matt Pocock skills](https://github.com/mattpocock/skills) are the engineering core; selected ADS capabilities remain temporarily as infrastructure utilities. See [the migration inventory](./docs/MATT-POCOCK-MIGRATION.md).

| Field | Value |
|-------|-------|
| version | **1.1.0** |
| status | **active** |
| freeze_date | 2026-06-19 |
| active_playbooks | 32 |
| bundled_skills | 28 |
| operational_paths | 4 |
| workflow_aliases | 14 (compatibility) |

---

## Quick Start

| Intent | Start here |
|--------|------------|
| Install on a machine | [Getting Started](./docs/GETTING-STARTED.md) |
| Bind or establish project context | `/setup-ads` — [command guide](./docs/SETUP-ADS.md) |
| Begin a later work session | `/ads` |
| Report broken behavior | `Bug Fix: …` — [bug guide](./docs/BUG-FIX.md) |
| Understand coding versus AFK | [User Flow](./docs/USER-FLOW.md) |

After one-time `install-cli.sh`:

```bash
# From any folder — creates ./my-app here:
ai-new my-app "Your idea in one line"
cd my-app && grok

# Or scaffold the current folder:
cd my-app && ai-new && grok
# chat: /setup-ads
```

The canonical interaction policy is [docs/USER-FLOW.md](./docs/USER-FLOW.md). Specialized guides link to it rather than redefining the workflow.

---

## v1.1 Release Bundle (current)

Frozen artifacts: [`release/v1.1/`](./release/v1.1/)

| Document | Description |
|----------|-------------|
| Platform Manifest | Standalone execution scope, sign-off |
| Version Report | Component versions at freeze |
| Bundled Skills | 19 slash skills in the frozen v1.1 release snapshot; see `skills/MANIFEST.yaml` for the live runtime |

**v1.0 playbook substrate** (immutable): [`release/v1.0/`](./release/v1.0/)

---

## Structure

| Directory | Purpose |
|-----------|---------|
| `release/v1.0/` | Frozen v1.0 release bundle |
| `docs/` | Platform documentation |
| `workflows/` | Workflow engine + specs + phase DAGs |
| `playbooks/` | Agent skill specifications (SSOT) |
| `templates/` | Artifact templates |
| `checklists/` | Quality self-checks |
| `standards/` | Engineering standards + contracts |
| `skills/` | **Bundled slash skills (SSOT)** — live inventory in `skills/MANIFEST.yaml` |
| `scripts/` | CLI + server AFK (`task-run-server`, `task-run-poll`) + CI validation |

---

## CI Validation

```bash
./scripts/verify-standalone.sh    # bundled skills + symlinks (v1.1 gate)
./scripts/verify-catalog.sh
./scripts/sync-routing-graph.sh
./scripts/simulate-workflow.sh all
```

---

## Roadmap

v1.1 is frozen (standalone execution). v1.0 playbook substrate unchanged. See [release/v1.0/ROADMAP-v2.md](./release/v1.0/ROADMAP-v2.md) for v1.2+.
