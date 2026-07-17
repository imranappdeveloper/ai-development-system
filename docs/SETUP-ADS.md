# `/setup-ads` Command Guide

Use `/setup-ads` once when binding a new or existing project, or when its foundational context needs rebuilding.

**Workflow SSOT: [USER-FLOW.md](./USER-FLOW.md).** The executable setup contract is [`skills/setup-ads/SKILL.md`](../skills/setup-ads/SKILL.md).

## Before running it

Install and bind the OS:

```bash
check-cli
cd /path/to/project
ai-new
```

Then open the project in Grok or Antigravity.

## What to say

New project:

```text
/setup-ads
New project: <one-line idea>
```

Existing project:

```text
/setup-ads
Existing project: <what the codebase does> — <current goal>
```

## What the command owns

1. Validate CLI and portable paths.
2. Bind or refresh managed project files with `ai-new`.
3. Configure project-agent and optional AFK support.
4. Use `/grill-me` for a new project or `/grill-with-docs` for existing code.
5. Update `CONTEXT.md` and defer unresolved questions.
6. Present a short alignment summary for `yes` or one correction.
7. Hand subsequent work to [USER-FLOW.md](./USER-FLOW.md).

Setup does not require the user to read files under `work/` or `playbooks/`.

## What the user says

| Situation | Response |
|-----------|----------|
| Alignment summary is correct | `yes` |
| A real fork appears | `A`, `B`, or `C` |
| One coherent task is ready | `Start coding` |
| A multi-task batch is ready | `Start AFK` (local tmux) |

## Related guides

- Installation: [GETTING-STARTED.md](./GETTING-STARTED.md)
- Kickoff modes: [PROJECT-KICKOFF.md](./PROJECT-KICKOFF.md)
- Batch server: [AFK-TASK-RUN.md](./AFK-TASK-RUN.md)
- Bug reports: [BUG-FIX.md](./BUG-FIX.md)
