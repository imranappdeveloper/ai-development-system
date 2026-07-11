# Workflow Engine

| Field | Value |
|-------|-------|
| document_id | WF-ENGINE-001 |
| version | 1.0.0 |
| status | active |
| owner | Workflow Owner |
| updated | 2026-06-18 |

---

## 1. Purpose

The workflow engine **routes work** through phased skill sequences under ORCH-PROJECT. It defines *what* runs and *when* — not *how* skills execute (playbooks) or *how* ticks run (`DESIGN.md`).

## 2. Architecture

```mermaid
flowchart LR
    INT[Requirement check / intake]
    PATH[4 operational paths]
    IDX[INDEX.md catalog]
    SPEC[workflows/specs/*.yaml]
    PHASES[WF-*/phases.yaml]
    ORCH[ORCH-PROJECT]
    GATES[gates.yaml]

    INT --> PATH
    PATH --> ORCH
    ORCH --> SPEC
    ORCH --> PHASES
    ORCH --> GATES
    SPEC --> IDX
```

### SSOT split

| Concern | SSOT | Consumed by |
|---------|------|-------------|
| Public operational routing | `WORKFLOW-REGISTRY.yaml` `operational_paths` | User flow, intake, ORCH-PROJECT |
| Compatibility workflow aliases | `WORKFLOW-REGISTRY.yaml` `workflows` | Frozen specs, phase DAGs, historical artifacts |
| Workflow specification | `workflows/specs/WF-*.yaml` | Humans, MS-workflow-review |
| Execution DAG | `workflows/WF-*/phases.yaml` | ORCH-PROJECT ROUTE step |
| Skill dependencies | `skill-dependency-graph.yaml` | Planning; phases derived |
| Gate registry | `gates.yaml` | ORCH-PROJECT, specs |
| Routing eligibility | `routing-matrix.yaml` | ORCH-PROJECT preflight |

**Rule:** `phases.yaml` MUST align with its `specs/WF-*.yaml` `execution_sequence`. Spec is normative for inputs/outputs/gates; phases are machine execution.

## 3. Operational paths

| Path | Purpose | Optional modifiers |
|------|---------|--------------------|
| **Kickoff** | Establish context for a new or existing project | new, existing |
| **Change** | Deliver a coherent change or planned batch | security, performance, testing, documentation |
| **Bug** | Reproduce, diagnose, fix, and regression-test | security/performance when relevant |
| **Release / Maintenance** | Ship, operate, or maintain the system | release, maintenance |

Modifiers select relevant checks or skills; they do not create another end-to-end user workflow.

## 4. Compatibility aliases

Existing `WF-*` IDs remain valid compatibility aliases. The registry maps every alias to one operational path. This preserves frozen specs, phase DAGs, Work Records, and external integrations without exposing 14 routing choices to users.

Discovery and PRD are supporting Change slices. Security, performance, testing, and documentation are Change modifiers. The exact alias table is machine-owned by `WORKFLOW-REGISTRY.yaml`.

## 5. Lifecycle

```text
1. Human request → requirement check → operational path
2. Choose lean direct execution or full planning by ambiguity, impact, and execution size
3. Direct work runs the relevant skill/TDD without selecting a legacy workflow alias
4. Full/batch work may select a compatibility `WF-*` alias and load its frozen spec + phase DAG
5. Execute relevant checks/skills → verify → done
```

## 6. Workflow-level quality gates (G-WF)

| Gate | Applies | Criterion |
|------|---------|-----------|
| G-WF-01 | All | Spec + phases.yaml exist |
| G-WF-02 | All | Required skills in INDEX |
| G-WF-03 | All | Terminal gate in sequence |
| G-WF-04 | Slice | Entry prerequisites documented |
| G-WF-05 | End-to-end | Happy path in 11-test-plan (orchestrator) |

## 7. Failure recovery (engine-level)

| Code | Meaning | Engine action |
|------|---------|---------------|
| E-WF-PREFLIGHT | Missing input/artifact | Hold; list spec `inputs.required` |
| E-WF-GATE | Human reject | Abort or rewind per gate decision |
| E-WF-SKILL | Playbook escalation | Delegate to playbook recovery; then ORCH |
| E-WF-PLANNED | Skill status `planned` | Block invoke; human ack or waiver |
| E-WF-REWIND | DISC requires_re_intake | Reset to Intake per DESIGN §3 |

Per-workflow recovery tables live in each `specs/WF-*.yaml`.

## 8. Related documents

| Doc | Path |
|-----|------|
| Spec schema | `WORKFLOW-SPEC-SCHEMA.md` |
| Spec template | `_spec-template.yaml` |
| All specifications | `specs/README.md` |
| Workflow standard | `standards/engineering/STD-WF-001.md` |
| Orchestrator | `project-orchestrator/DESIGN.md` |
