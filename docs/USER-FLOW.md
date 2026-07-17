# User Flow — Questions & Options (No Document Reading)

**For users:** You never read spec files in `work/` or playbooks. The agent plans in the background and only talks to you through **short questions with options** and a concise implementation overview.

**For agents:** SSOT for user interaction. Internal gates (`H-INTAKE`, `H-FRAME`, `H-PLAN`, `H-DECOMPOSE`) are satisfied **silently** when the user picks an option, says **Start coding**, or says **Start AFK** — never expose gate names unless asked.

---

## Rules

| Rule | Detail |
|------|--------|
| **Requirement check** | Restate → context → impact → use cases → edge cases → confirm if unclear ([REQUIREMENT-CHECK.md](./REQUIREMENT-CHECK.md)) |
| **Skills from project** | Load `$AI_DEV_OS_HOME/skills/<name>/SKILL.md` only — see `skills/MANIFEST.yaml` |
| **No doc handoffs** | Never ask user to read `work/`, PRD, ISS, playbooks, or long summaries |
| **Planning depth** | Use the lightest durable artifact justified by ambiguity, impact, or execution size |
| **Operational path** | Route publicly as Kickoff, Change, Bug, or Release/Maintenance; legacy `WF-*` IDs are internal compatibility aliases |
| **Forks only** | Ask on misalignment, gaps, or related changes — not every UI micro-detail |
| **Always options** | End questions with **A / B / C** (and your recommendation) |
| **One question** | One question per message; wait for answer |
| **Spec & planning** | Full planning is conditional; clear direct tasks do not require intake, discovery, PRD, issues, or a lock doc |
| **Coding gate** | **Start coding** authorizes changes; `/implement` explicitly starts Matt implementation. **Start AFK** starts ADS batch execution |
| **Simple names** | Use *understand → plan → code* — not intake/frame/decompose |

---

## Phases (feature / new task)

### Interactive (human in chat)

```
understand → choose planning depth → choose lane ─┬─ direct: Start coding → /implement → done
     ↑            ↑                         └─ batch: /to-tickets → Start AFK → PRs
 requirement     full planning only
    check         when justified
```

### Direct coding (current chat)

Use the direct lane when all are true:

- One coherent task or bug
- A few related files or one tightly coupled module
- No useful parallel execution
- One result can be verified and handed back in this chat

Show the agreed change and ask for **Start coding**. After authorization, resolve the `implement` capability and show **Next: run `/implement`**. Implementation uses TDD and **compact one-pass** code review (`/code-review` — SAFE\|BLOCKING; no parallel Standards/Spec agents). Do not publish tickets merely to satisfy process.

The lean direct sequence is:

```text
requirement check → targeted inspection → short plan → Start coding → /implement → done
```

Escalate to full planning when any of these applies:

- Requirements or expected behavior are ambiguous
- Multiple user journeys or independently deployable tasks are affected
- An architectural, data-model, security, or compatibility decision must be recorded
- Several issues or PRs are expected
- The task changes foundational project context

When none applies, do not create intake, discovery, PRD, issue, or requirement-lock artifacts.

### AFK (local — `task-run-local.sh`)

After tasks published and you approve the overview:

```
task manager → one issue at a time → PR to dev → gates → squash-merge → done → refresh dev → next
```

| Mode | Where | Concurrency |
|------|-------|-------------|
| **Start AFK** | `task-run-local.sh --agent grok\|agy` (local tmux) | **one at a time** |

**Batch code runs locally via tmux.** Grill and planning can happen on any machine; AFK implementation uses the machine where you start `task-run-local.sh`.

**During AFK:** no questions. Agents read lock doc + issue slice; spot-check named files only. Ambiguity → `needs-info` + epic comment. **Stop the queue** on unsafe merge or failure.

**Agent squash-merges** into `dev` after conflict-free + required checks + AI review **SAFE** from the **persisted compact verdict** (fail-closed: missing/skipped/unknown/blocking stops the queue; no second diff analysis at merge); marks `done` only after merge; refreshes local `dev` from `origin/dev`. **Never merges `dev` → `main`.**

See [AFK-TASK-RUN.md](./AFK-TASK-RUN.md).

### 1. Understand

- Every request gets the requirement check and relevant context inspection.
- New/existing project kickoff uses `/setup-ads` and the appropriate grill.
- A clear task on a bound project skips kickoff and full specification.
- Update `CONTEXT.md` only when foundational domain language or decisions change.
- Ask only on misalignment, missing information, or a real fork.

**Do not** stop for Approve intake / frame / plan.

**Question format (misalignment only):**

```text
On Settings screen you asked for a notification toggle. Current code has no prefs model.

A) Add toggle on Settings only (simplest)
B) Add toggle + email template change
C) Something else — tell me

I recommend A because …
```

### 2. Conditional planning artifacts

Use `work/requirement-lock.md` for complex or batch work where it provides an execution contract. It may include:

- Current behavior | Your request | Agreed change | Files to touch | Confirmed forks

Use discovery, PRD, architecture, or issue artifacts only when their decision or handoff value exceeds their maintenance cost. The user does not read these artifacts unless they ask.

### 3. Choose the implementation lane

After the requirement check and any justified planning, classify the work by execution shape—not by whether it is called a feature, refactor, or bug.

| Shape | Lane |
|-------|------|
| One coherent task; few related files; one verification result | **Start coding** in this chat |
| Independently executable tasks; multiple PRs (sequential AFK) | **Start AFK** through `/task-run` |

For direct work, show a short plan:

```text
Agreed change: add the notification toggle and persist it in the existing settings model.

A) Start coding
B) Change the approach
C) Not yet

I recommend A because this is one coherent task with no useful parallel split.
```

For planned work, explicitly recommend `/to-spec`, then `/to-tickets`. After approved tickets exist, show the ADS batch overview:

```text
Buy-now — agreed changes:

Lot detail → add buy-now button when price set (fixed price from seller)
Checkout → skip bidding flow when buy-now used
…

Tasks for buy-now (epic draft):
1. buy_now_price field — blocked by: none
2. buy-now button on lot detail — blocked by: #1
3. checkout short-circuit — blocked by: #2

A) Publish and Start AFK (configured agent, local tmux)
B) Change the batch or execution agent
C) Not yet — change something

I recommend A on this machine with task-run-local.sh.
```

| User says | Agent does |
|-----------|------------|
| **A** | Publish issues + `task-run-local.sh --agent <configured> [--epic N]` |
| **B** | Adjust tasks or choose grok/agy, then show the overview again |
| **C — scope change** | Re-grill affected screens, update lock doc, show overview again |

User never reads full issue bodies. All doubts cleared **before** Start AFK.

**Legacy:** `--auto --lean` skips lock doc and overview — opt-in only, not default.

### 4. Code (AFK — no human)

Task manager processes **one issue at a time**. Subagent reads lock doc section + issue; **spot-checks** named files only. Full path: implement → review → PR to `dev` → gates → squash-merge → `done` after merge → refresh `origin/dev` → next. Stop on unsafe merge.

### 5. Done

Epic complete when all children are `done` (**merged** into `dev`). Release `dev` → `main` remains manual.

---

## Bug fix (same principles)

1. `/triage` + `/diagnose` — automatic
2. Silent artifacts in `work/`
3. **Fix plan** as options (not a doc):

```text
Cause: quiet-hours check uses UTC not user timezone

A) Start coding — fix timezone in notification service
B) Different approach — <short alt>
C) Need one more detail — <question>

I recommend A.
```

4. **Start coding** → explicitly recommend `/implement` → implement + verify
5. Short done summary

Max **2** user decision points per bug: plan options + Start coding.

---

## What the user says (only these)

| Phrase | When |
|--------|------|
| `yes` | After kickoff or lock-doc alignment summary |
| `A` / `B` / `C` | Any fork or overview gate question |
| **Start AFK** | After overview approved (local tmux) |
| **Start coding** | One coherent task or bug; no GitHub queue required |
| `Done.` | Optional — close out work |
| `/feedback` | Report OS friction anytime |
| `/usage-report` | Full usage rollup + recommendations |
| `Bug Fix: …` | Start bug path |

---

## Agent never

- Dump artifacts for user to read
- Implement without **Start AFK** (multi-task batch) or **Start coding** (one coherent task/bug)
- Re-explore codebase for requirements at AFK time (spot-check lock doc files only)
- Guess product behaviour not recorded in lock doc or issue
- Ask approval for intake / frame / plan / decompose
- Use gate IDs in user-facing text
- Skip options on real forks

## References (agent only)

| Doc | Topic |
|-----|-------|
| [SETUP-ADS.md](./SETUP-ADS.md) | Kickoff |
| [BUG-FIX.md](./BUG-FIX.md) | Bug path |
| [PROJECT-KICKOFF.md](./PROJECT-KICKOFF.md) | Kickoff detail |
| [AFK-TASK-RUN.md](./AFK-TASK-RUN.md) | Task manager + server tmux |
| [REQUIREMENT-CHECK.md](./REQUIREMENT-CHECK.md) | Validate user input before acting |
| `templates/requirement-lock/template.md` | Lock doc structure |
| [USAGE-FEEDBACK.md](./USAGE-FEEDBACK.md) | Snapshots, `/feedback`, `/usage-report` |
