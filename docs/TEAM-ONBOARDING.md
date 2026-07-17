# Team Onboarding — macOS and Ubuntu

This guide covers machine and repository onboarding for team members.

**Workflow SSOT: [USER-FLOW.md](./USER-FLOW.md).** Installation details are owned by [GETTING-STARTED.md](./GETTING-STARTED.md).

## Each machine

```bash
git clone git@github.com:imranappdeveloper/ai-development-system.git ~/ai-development-system
cd ~/ai-development-system
./scripts/install-cli.sh
source ~/.zshrc    # macOS
# source ~/.bashrc # Ubuntu

check-cli
ai-paths check
./scripts/verify-standalone.sh
```

Machine-specific paths belong in the shell environment or `ai-dev-os.local.yaml`; never commit `/Users/...` or `/data/...` paths.

## Join an existing bound project

```bash
git clone <project-repository>
cd <project>
ai-new
check-integration
```

`ai-new` merges new managed instruction blocks and preserves application code and custom instructions.

Open the project and run `/ads` for routine work. Use `/setup-ads` only when foundational context is missing or needs rebuilding.

## Start a new project

```bash
mkdir -p ~/projects/my-app
cd ~/projects/my-app
ai-new
```

Then:

```text
/setup-ads
New project: <one-line idea>
```

## Bind existing code for the first time

```bash
cd /path/to/repository
ai-new
```

Then:

```text
/setup-ads
Existing project: <what it does> — <current goal>
```

## Shared team rules

- Commit portable project bindings: `AGENTS.md`, `ai-dev-os.yaml`, relevant `docs/agents/`, and agreed context.
- Do not commit machine-local overrides or secrets.
- Use **Start coding** for one coherent task or bug.
- Use **Start AFK** (local tmux) for independently executable batches.
- Merge AFK-created PRs according to the repository's review policy.

## Command reference

| Command | Purpose |
|---------|---------|
| `check-cli` | Verify machine installation |
| `ai-new` | Bind or refresh managed project files |
| `check-integration` | Validate a bound project |
| `/setup-ads` | Establish foundational project context |
| `/ads` | Run the routine session preflight |
| `task-run-local.sh` | Execute a multi-task AFK batch locally (tmux, sequential) |

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| CLI command missing | Re-run `install-cli.sh`, then source the shell profile |
| Project instructions are stale | Run `ai-new`, then `check-integration` |
| Wrong repository was bound | Change to the actual module/project root and run `ai-new` |
| AFK is unavailable locally | Use direct coding for one coherent task, or run the batch on Ubuntu |

See [MULTI-MACHINE.md](./MULTI-MACHINE.md) for path resolution and [AFK-TASK-RUN.md](./AFK-TASK-RUN.md) for server operation.
