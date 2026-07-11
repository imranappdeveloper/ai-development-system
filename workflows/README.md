# Workflows

Workflow engine for the AI Dev OS — specifications + execution DAGs. **Does not implement skills.**

| Path | Purpose |
|------|---------|
| [ENGINE.md](./ENGINE.md) | Workflow engine architecture |
| [WORKFLOW-REGISTRY.yaml](./WORKFLOW-REGISTRY.yaml) | Machine catalog |
| [WORKFLOW-SPEC-SCHEMA.md](./WORKFLOW-SPEC-SCHEMA.md) | Reusable spec schema |
| [_spec-template.yaml](./_spec-template.yaml) | Authoring template |
| [specs/](./specs/) | Normative workflow specifications |
| [WF-*/](./) | Per-workflow `phases.yaml` execution DAG |
| [project-orchestrator/](./project-orchestrator/) | Routing, gates, orchestrator design |

## Operational paths

| Path | Covers |
|------|--------|
| Kickoff | New and existing project context |
| Change | Features, enhancements, refactors, testing, docs, security/performance concerns, discovery/PRD slices |
| Bug | Reproduction, diagnosis, fix, regression test |
| Release / Maintenance | Shipping and operations |

Security, performance, testing, and documentation are modifiers that select relevant checks or skills.

## Compatibility workflow aliases

The 14 `WF-*` IDs and their specs/DAGs remain available for existing artifacts and integrations. Their operational-path mapping is defined only in [WORKFLOW-REGISTRY.yaml](./WORKFLOW-REGISTRY.yaml). New user-facing decisions use the four paths above.

## SSOT chain

```text
specs/WF-*.yaml  →  normative (inputs, gates, standards)
WF-*/phases.yaml →  execution DAG for ORCH-PROJECT
skill-dependency-graph.yaml → derived execution_graphs (must align)
```
