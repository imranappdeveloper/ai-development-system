# Bundled Skills — AI Dev OS

> Migration compatibility bundle: new engineering workflows use pinned `mattpocock/skills`. Local skills remain until the matching migration gate passes; ADS infrastructure utilities may be retained as CLI commands.

**SSOT:** `$AI_DEV_OS_HOME/skills/<name>/SKILL.md`  
**Manifest:** [MANIFEST.yaml](./MANIFEST.yaml)  
**Install:** `./scripts/install-cli.sh` symlinks to `~/.grok/skills/` and `~/.gemini/config/skills/` for slash-command discovery (grok + agy).

Agents **always** load from `$AI_DEV_OS_HOME/skills/` — never `~/.agent-skills/shared/`.

## Required skills (29)

| Group | Skills |
|-------|--------|
| OS bind + session | `ads`, `setup-ads`, `sync-project`, `setup-project-agents`, `setup-task-run` |
| Grill | `grill-me`, `grill-with-docs` |
| Plan + publish | `plan-to-issue-v2` (default: lock doc → overview → publish), `grill-for-planning`, `plan-synthesis`, `plan-review`, `to-issues`, `to-prd` |
| AFK execute | `task-run` → `work-to-pr-v2`, `issue-spec-review`, `pr-readiness-check`, compact `review-requirement` / `code-review` (SAFE\|BLOCKING), `tdd` |
| Bug | `triage`, `diagnose` |
| Feedback + navigation | `feedback`, `usage-report`, `observe`, `resolve-screen` |
| Task Manager intake | `plan-work` (orchestration), `plan-task`, `add-task` (require repository Client → Project binding) |

Verify: `check-cli`
