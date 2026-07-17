# Matt Pocock Skills Migration

Target: Matt Pocock skills are the only engineering skill system. ADS keeps temporary infrastructure utilities as ordinary CLI capabilities until replacement tests pass.

## Target

```text
Matt engineering skills
├── setup + domain context
├── grill → spec → tickets
└── implement → TDD → code review

ADS utilities
├── portable install / integration checks
├── optional AFK runner
└── optional Graphify resolver
```

## Inventory

| Current component | Target | Phase |
|---|---|---:|
| `setup-project-agents` | `setup-matt-pocock-skills` | 2 |
| `grill-me`, `grill-with-docs` | Matt versions | 2 |
| `to-prd` | `to-spec` | 2 |
| `to-issues` | `to-tickets` | 2 |
| Direct implementation flow | `implement` | 3 |
| `tdd` | Matt `tdd` | 3 |
| `diagnose` | `diagnosing-bugs` | 3 |
| Review skills | ADS compact `code-review` (one-pass SAFE\|BLOCKING; no parallel Standards/Spec agents) | 3 |
| `ads`, `sync-project` | Retain temporarily as utilities | 4 |
| `task-run`, `work-to-pr-v2` | Retain only if AFK remains useful | 4 |
| `observe`, `resolve-screen` | Keep only with usage evidence | 4 |
| Playbooks, gates, workflow aliases | Archive after migration tests | 5 |

## Safety gates

| Gate | Required proof |
|---|---|
| Setup | Existing and new repos configure without overwriting custom instructions |
| Planning | `to-spec` and `to-tickets` publish correctly to the configured tracker |
| Coding | `implement` uses TDD and **compact one-pass** code review (SAFE\|BLOCKING) at agreed seams |
| Bugs | Diagnosis produces a confirmed cause and regression test |
| Rollback | Legacy skills remain available until the matching gate passes |

## Invocation

Preserve Matt's upstream split:

- User-invoked orchestrators: setup, grill, spec, tickets, implement
- Model-invoked disciplines: TDD, diagnosis, review, prototype, domain modeling

Do not mark every skill user-only; that would prevent orchestrators from composing the engineering disciplines.

## Hybrid capability routing

| ADS stage | Matt capability | Explicit command |
|---|---|---|
| Setup | `setup` | `/setup-matt-pocock-skills` |
| Alignment | `grill` | `/grill-with-docs` |
| Specification | `spec` | `/to-spec` |
| Breakdown | `tickets` | `/to-tickets` |
| Coding | `implement` | `/implement` |

ADS runs `resolve-skill-capability.sh <capability>` and recommends the command. Missing capabilities stop the stage with installation guidance; they never trigger a silent legacy fallback.

## Current phase

✅ Phase 1 — source policy and inventory

✅ Phase 2a — capability map, availability resolver, and explicit handoffs

⏳ Phase 2b — pin installed Matt version and replace remaining setup/planning references

⏳ Phase 3 — replace implementation, bug, and review flows
  - **Review (ADS policy):** global compact one-pass — `skills/code-review` + `review-requirement`; inspect diff once; cover requirement fit, bugs, critical risks, critical standards only; skip style/tooling; explicit SAFE\|BLOCKING; persist and reuse for GitHub PR + AFK merge; only SAFE auto-merges (fail-closed). Parallel Standards/Spec reviewer agents are forbidden on ADS-bound projects.

⏳ Phase 4 — convert retained ADS capabilities to ordinary CLI utilities

⏳ Phase 5 — archive legacy playbooks and workflow engine
