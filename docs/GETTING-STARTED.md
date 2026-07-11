# Getting Started

Install AI Development OS once per machine, verify it, and bind a project.

**Workflow SSOT: [USER-FLOW.md](./USER-FLOW.md).** This guide covers installation only; it does not redefine how work moves from requirements to code.

## Install once per machine

```bash
git clone <your-repo-url> ~/ai-development-system
cd ~/ai-development-system
./scripts/install-cli.sh
source ~/.zshrc    # macOS
# source ~/.bashrc # Ubuntu
```

`install-cli.sh` configures `AI_DEV_OS_HOME`, installs command links, and exposes the bundled skills listed in `skills/MANIFEST.yaml`.

## Verify the installation

```bash
check-cli
ai-paths check
cd "$AI_DEV_OS_HOME"
./scripts/verify-standalone.sh
```

All commands should pass before binding a project.

## Bind a project

Existing or empty folder:

```bash
cd /path/to/project
ai-new
```

Create a project folder from anywhere:

```bash
ai-new my-app "One-line project idea"
cd my-app
```

`ai-new` is idempotent. It creates or merges the OS binding without overwriting application code.

Then open the project in your agent and say:

```text
/setup-ads
```

See [SETUP-ADS.md](./SETUP-ADS.md) for command behavior and [PROJECT-KICKOFF.md](./PROJECT-KICKOFF.md) for the difference between new and existing projects.

## After an OS update

```bash
cd "$AI_DEV_OS_HOME"
git pull
./scripts/install-cli.sh

cd /path/to/project
ai-new
```

The final `ai-new` merges new managed blocks into the bound project.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `ai-new` not found | Re-run `install-cli.sh`, then source the shell profile |
| `AI_DEV_OS_HOME` unresolved | Run `ai-paths machine-setup` or re-run the installer |
| Existing project lacks `CONTEXT.md` | Run `/setup-ads`; existing-project kickoff builds it |
| Integration drift after an update | Run `ai-new`, then `check-integration` |

## Related guides

| Need | Guide |
|------|-------|
| Workflow and coding authorization | [USER-FLOW.md](./USER-FLOW.md) |
| New versus existing kickoff | [PROJECT-KICKOFF.md](./PROJECT-KICKOFF.md) |
| Multi-machine paths | [MULTI-MACHINE.md](./MULTI-MACHINE.md) |
| Team setup | [TEAM-ONBOARDING.md](./TEAM-ONBOARDING.md) |
| Bug handling | [BUG-FIX.md](./BUG-FIX.md) |
| AFK batches | [AFK-TASK-RUN.md](./AFK-TASK-RUN.md) |
