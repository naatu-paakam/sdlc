# 10 — Parallel agents: when to spin them up, and how

Helper agents can speed up work, but every hand-off loses detail and costs tokens. In the Daycare
sessions most work was done by one agent, with background commands doing the waiting. Helper agents
paid off for a few specific shapes of work.

---

## 1. Good uses

| Shape of work | Example | Why it helps |
|---|---|---|
| **Independent research in parallel** | "How do Supabase Storage signed uploads work?" while the main agent fixes a bug | Main thread keeps the conclusion, not the page dumps |
| **Broad code search** | "Find every place a check-in code is generated, validated or displayed" across UI, functions, SQL | Many files read; only the map comes back |
| **Independent implementation tracks** | Phone layout for Portal admin while another track writes tests for a different area | Truly separate files, merged later |
| **A second, unanchored review** | "Review this diff for security issues" given the diff, not your conclusion | Fresh eyes find what you rationalised |
| **Filtering review findings** | One verifier per finding to rule out false positives | Parallel and independent |
| **Side quests** | Writing a backlog issue while the suite runs | Doesn't block the main thread |

## 2. Bad uses

- A lookup whose target you already know (one grep is cheaper).
- Anything needing the owner's decision — the helper can't ask.
- Work on the same files as the main thread (merge conflicts, lost edits).
- Database writes, migrations, pushes, merges — keep irreversible steps in the main thread with
  the owner's approval.
- Running Playwright in two agents at once against the shared database (each run's teardown wipes
  the other's data).
- "Confirm my hypothesis" — a helper handed your conclusion tends to return it confirmed.

---

## 3. Briefing a helper (the brief is all it knows)

Template:

```
Goal: <one sentence, the outcome you need back>.
Context: <repo path, stack, the files/dirs worth reading, what you've already ruled out>.
Scope: <exactly what to do and NOT do — e.g. read-only; don't edit files; don't run tests>.
Constraints: security gate (no secrets in output), no network calls to unknown hosts, no DB writes.
Return: <the shape of the answer — a list of file:line with one-line notes; a yes/no with evidence>.
```

Example (real shape):

```
Goal: list every code path that creates, changes, validates or displays a person's check-in code.
Context: repo ~/NaatuPaakam/daycare-portal (React + Supabase). Check src/, netlify/lib/, and
supabase/migrations/ (later migrations override earlier ones; the newest definition wins).
Scope: read-only. Don't edit or run anything.
Return: a table — path:line, what it does (create/validate/display), which role can reach it.
```

---

## 4. Running helpers

- Launch independent helpers **in the same step** so they run concurrently.
- Don't do the delegated work yourself while waiting; do something else or wait.
- Don't predict or invent a helper's result; wait for it.
- Relay what matters to the owner — the helper's report isn't shown to them.
- Verify a helper's claims that you'll act on (open the cited lines).

---

## 5. Multi-agent workflows (bigger orchestration)

For large, well-specified jobs (e.g. "review every spec file for loose selectors and fix them"),
an orchestrated workflow can fan out many agents with a verification phase. Only when the owner
explicitly asks for that scale — it costs many times a single agent. Pattern: one agent per
dimension or file group → one verifier per agent's findings → merge results → main agent applies
and tests.

---

## 6. What actually sped things up most (honest note)

Not parallel agents, but:

1. Memory and instructions removing repeated explanations.
2. Running the 30-minute suite in the background while investigating the next request.
3. Single-command polling loops for deploys instead of many check-ins.
4. Bundling related work into one PR (one preview, one merge, one production check).
5. Asking one well-formed question instead of several rounds.
