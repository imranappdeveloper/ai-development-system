# Bug Fix — Report Once, Agent Does the Rest

**For users:** Paste one message. Agent triages, reproduces, finds root cause, proposes a fix plan, implements with `/tdd`, verifies. You only approve **formatted summaries** — never read playbooks.

**For agents:** This doc is the SSOT when the user reports a bug. Run triage and diagnosis automatically; persist an artifact only when it carries durable diagnostic or handoff value.

| Trigger | Example |
|---------|---------|
| `Bug Fix:` | `Bug Fix: push fires during quiet hours` |
| `bug:` | `bug: CSV export empty for large lists` |
| `fix:` | `fix: login redirect loop on Safari` |
| Broken / failing | `Notifications are not working since yesterday` |

---

## User message (copy-paste)

```text
Bug Fix: <what is broken — one line>

Details: <steps, expected vs actual, errors, when it started — whatever you have>
```

Optional extras: screenshots, stack traces, environment. **No work_id, no playbook names required.**

---

## Agent flow (automatic)

```mermaid
flowchart TD
    A[User: Bug Fix message] --> B[/triage — enough info?]
    B -->|missing detail| Q[One clarifying question]
    Q --> B
    B -->|ok| C[/diagnose — reproduce + root cause]
    C --> E["Fix Plan"]
    E -->|Start coding| F[/tdd — implement fix]
    F --> G[Short done summary]
    G --> H[Verify]
    H --> I[Done]
```

### Phase 0 — Triage (`/triage`)

Load skill: `$AI_DEV_OS_HOME/skills/triage/SKILL.md`.

| Do | Don't |
|----|-------|
| Classify as **bug** | Ask user to read triage docs |
| Check reporter gave enough to reproduce | Run full issue-tracker workflow unless project uses GitHub issues |
| **One** clarifying question if repro impossible | Grill with many questions |

If detail is thin, ask **one** question only:

```text
I need one thing to reproduce: <specific question>
```

### Phase 1 — Diagnose (`/diagnose`)

Load skill: `$AI_DEV_OS_HOME/skills/diagnose/SKILL.md`.

| Step | Agent action |
|------|----------------|
| Feedback loop | Build failing test / script / repro (Phase 1 of diagnose) |
| Reproduce | Confirm user's symptom — not a nearby different bug |
| Root cause | Rank hypotheses; instrument; confirm cause |
| Fix approach | Choose minimal fix; note regression-test seam |

**Do not** ask the user to run diagnostic commands unless environment access is blocked.

### Phase 2 — Record only durable evidence

Do not create intake, PRD, issue, or requirement-lock artifacts for a clear, one-bug fix.

Write a diagnosis artifact only when the cause, evidence, rollback concern, or handoff must survive the chat. Escalate to the full planning/batch path when the bug spans multiple independently executable fixes or requires a product/architecture decision.

The regression test and final verification output are always required; extra process documents are not.

### Phase 3 — Fix plan (options — not a document)

Present cause + fix as **A/B/C** per [USER-FLOW.md](./USER-FLOW.md). Wait for option or **Start coding**.

```text
Bug: {one line}
Cause: {plain English}

A) Start coding — {fix approach in one line}
B) Different approach — {short alt}
C) Need one detail — {single question}

I recommend A because …
```

On **Start coding** (A): record authorization internally and proceed to implement.
On **B**: one follow-up options question. On **C**: one answer, then re-offer A/B/C.

### Phase 4 — Implement (`/tdd`)

Load **`/tdd`**. Run `PB-implement-*` lane (backend / frontend / mobile / devops per issue).

- RED: regression test for confirmed bug
- GREEN: minimal fix
- Refactor if needed
- Persist an implementation note only when needed for a handoff or audit

**No checkpoint mid-implement** — run to completion unless blocked (missing access, ambiguous fix).

### Phase 5 — Done summary

Short summary (≤6 lines): cause, files changed, test pass. Run `PB-verify` silently.

### Phase 6 — Done

Report the cause, changed behavior, files touched, and verification result in at most six lines. Mention durable artifacts only if one was actually needed.

---

## User vocabulary

| You say | Meaning |
|---------|---------|
| `A` / `B` / `C` | Pick option on fix plan |
| **Start coding** | Begin implementation |
| `Done.` | Close out bug work |

Never required: gate IDs, work IDs, playbook names, or `AI_DEV_OS_HOME` (the agent reads project configuration).

---

## When the agent may ask you (exceptions)

| Situation | Agent asks |
|-----------|------------|
| Cannot reproduce | One specific repro step or access |
| Two equally valid fixes | Which behavior you prefer (A vs B) |
| Needs credentials / prod access | Permission or staging URL |
| Otherwise | **Nothing** — use checkpoints only |

---

## Proof the OS was used

The observable proof is a confirmed reproduction, a regression test that fails before the fix, the minimal passing fix, and final verification. A durable diagnosis or handoff artifact is additional proof when the situation requires one.

Every reply: OS status footer on the **last line only** — [OS-STATUS-FOOTER.md](./OS-STATUS-FOOTER.md).

---

## References

| Doc | Role |
|-----|------|
| [GETTING-STARTED.md](./GETTING-STARTED.md) | OS install |
| [PROJECT-KICKOFF.md](./PROJECT-KICKOFF.md) | New projects & features |
| `workflows/WF-BUGFIX/phases.yaml` | Workflow spine (agent internal) |
