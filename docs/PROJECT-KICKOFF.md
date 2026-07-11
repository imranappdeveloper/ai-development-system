# Project Kickoff

Kickoff establishes project context. Users answer short questions; the agent maintains `CONTEXT.md` and internal artifacts.

**Workflow SSOT: [USER-FLOW.md](./USER-FLOW.md).** Command details live in [SETUP-ADS.md](./SETUP-ADS.md).

## New project

Start with:

```text
/setup-ads
New project: <one-line idea>
```

The agent uses `/grill-me` to clarify:

- Problem and target users
- Main use cases and journeys
- MVP boundaries
- Platforms and integrations
- Constraints, success criteria, and domain language

The agent does not grill standard engineering practices such as TDD, linting, or folder layout unless they materially change the product.

## Existing project

Start with:

```text
/setup-ads
Existing project: <codebase> — <current goal>
```

The agent uses `/grill-with-docs` to inspect relevant code and clarify:

- Current behavior versus the requested outcome
- Module and integration boundaries
- Known pain points and constraints
- Existing domain terminology
- Assumptions that conflict with the implementation

The binding is additive: `ai-new` preserves application code and custom project instructions.

## Kickoff completion

The agent presents a short alignment summary. The user replies `yes` or corrects one point. Unknowns go to `docs/OPEN-QUESTIONS.md`; users are not asked to review internal specifications.

After alignment, [USER-FLOW.md](./USER-FLOW.md) decides between:

- **Start coding** for one coherent task or bug
- **Start AFK** for independently executable tasks or multiple PRs

## Boundaries

- Kickoff is not repeated for every small task.
- `/ads` is the lighter preflight for later sessions.
- Bugs use [BUG-FIX.md](./BUG-FIX.md).
- Machine installation belongs in [GETTING-STARTED.md](./GETTING-STARTED.md).
