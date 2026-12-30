# 00 — Reflections: what made this work

A candid look back at building the Daycare Portal with an AI agent: what made fast, safe delivery
possible with few prompts, what went wrong, and what to keep or change. Every rule in this kit traces
back to something here.

---

## 1. What made it possible

### 1.1 Corrections were captured once and applied forever

The single biggest multiplier. Every time the product owner corrected the agent ("don't push before
I test", "use the school's administrator, not a support email", "include both in the same PR to
minimise deployments"), the agent wrote it down as a **feedback memory** with three parts:

- the rule,
- **Why:** the incident or reason behind it,
- **How to apply:** the concrete trigger and action.

Next session, the rule was loaded automatically and the owner never had to say it again. Over time
the owner's prompts got *shorter* because the shared context got *richer*. Examples of rules that
started as one-off corrections:

| Correction (owner's words, paraphrased) | Became |
|---|---|
| "Code was pushed before testing the migration" | Test before push; full suite before every push |
| "I want to browser-test before it hits the repo" | Hold every push until the owner confirms |
| A service key committed in 114 commits | Security gate on every file write, double confirmation |
| "Include both in the same PR" | Bundle related work; every merge deploys production |
| "Copilot found 9 highs you missed" | Self-review (code + security) before every PR |
| "Emojis look ChatGPT-style on the landing page" | SVG icons, no fluffy fine print, positive tone |
| "Point them to their school's administrator" | User-facing message rules |

**Keep doing:** treat every correction as a gift. Save it with *why*, not just *what*, so edge
cases can be judged later.

### 1.2 A repo instruction file the agent reads first

`CLAUDE.md` at the repo root held the security gate, seven numbered rules, the stack, the dev
server port, the test command and the "never run two test processes at once" warning. Short,
imperative, and loaded at the start of every session. It is the contract; memory is the experience.

### 1.3 The owner as decider and tester, the agent as engineer

The owner never wrote code or specs. Requests were one or two sentences plus a screenshot:
*"password eye shows reverse action, snippet attached. its in registration time"*. The agent:

1. found the cause in code (the icon showed the action, not the state),
2. found *every* place with the same pattern (the check-in code card too),
3. fixed it, added a `TC-` test, updated four guides, the CHANGELOG and TESTS.md,
4. ran the suite and reported in plain words.

The owner then tested in the browser and said "yes". That split — owner decides and verifies
behaviour, agent does everything else and proves it — is what keeps prompts few.

### 1.4 Asking the right question, with a recommendation

When a decision was genuinely the owner's, the agent asked **one** focused question with 2–3
concrete options and a recommendation, each option stating its consequence. Example: deleting a
user who is a contact on two children failed. The agent found the cause, then asked what should
happen to that person's check-in code (keep one code / new code per entry / codes stop working).
The owner answered in their own words ("recycled, contact remains without registration, loses
access to both children") and the agent turned that into a trigger, a test, guide text — and a
memory entry recording the decision and its date.

**Keep doing:** investigate first, then ask; never ask what the code can answer.

### 1.5 Tests as the contract, against the real thing

~600 Playwright tests ran against the real Supabase project (the same one production uses), with
throwaway `TC-` data and two protected test schools. This caught real policy, trigger and RPC
behaviour that mocks would have hidden. Two habits mattered most:

- **Reproduce before fixing.** The delete-user test was written first and *failed with the exact
  error the owner saw*; only then was the migration applied and the test went green.
- **A test per behaviour, positive and negative.** "Graduated child: Check In disabled with a
  reason" *and* "active child: Check In enabled" *and* "server refuses a graduated check-in".

### 1.6 Verify outcomes, not intentions

"Deploy ready" is not "live". The agent checked:

- the **deploy preview's JavaScript bundle** contained the new strings before merging,
- **production's bundle** matched after merging,
- the **database** (trigger exists, grants correct, migration recorded) after every migration,
- a **screenshot** of the changed UI after every UI commit.

This habit came from an incident: production had silently stayed on a three-month-old deploy.

### 1.7 Dry runs on production, safely

Migrations were first executed inside one `DO` block that ran the whole migration *plus a real
scenario* (e.g. actually deleting the affected user) and then raised an exception, so everything
rolled back. The exception message carried the results. Then the agent checked nothing stayed
applied. Only after the owner's "yes" was the migration applied for real. ([05](05-supabase-database.md))

### 1.8 Few deploys, clear history

Related fixes were bundled on one branch and one PR. The PR body listed every migration with its
applied version. The CHANGELOG marked unmerged entries "(in review)" and the next PR removed the
tag, so no PR existed just to edit docs.

### 1.9 Background work and waiting without wasting turns

The 30-minute suite ran in the background while the agent investigated the next bug, wrote docs or
answered a question. Deploy polling was a single loop command, not repeated manual checks. Code
edits that would restart the dev server were deferred until the suite finished.

---

## 2. What went wrong, and the rule it produced

| What happened | Impact | Rule now |
|---|---|---|
| Service-role key hardcoded in a seed script and a test; committed in 114 commits | Key rotation before the repo could go anywhere public | Security gate; secrets only in `.env`; ask twice ([07](07-security-review.md)) |
| Two RLS policies queried each other's tables | **36-minute outage**: every read of those tables failed with "infinite recursion" | Cross-table lookups via SECURITY DEFINER helpers; after any policy change, read every table as every role ([05](05-supabase-database.md)) |
| Postgres functions executable by PUBLIC by default | Anyone with the public key could call admin RPCs (audit finding) | `revoke ... from public, anon` on every function, explicit grants, caller check inside |
| Users could update their own `role` column | Self-promotion to platform admin possible | Guard privilege columns with a trigger |
| Production locked to an old deploy | Fixes "shipped" but weren't live for months | Verify the production bundle after every merge |
| Deleting a profile left the sign-in account | Deleted people could still sign in and get reset emails | User deletes go through a server function that removes both; check for orphans after touching deletes |
| FK `on delete set null` fired a guard trigger | Deleting a user failed | Remember FK actions are UPDATEs on the child table; triggers fire |
| Same, row by row, with a "one code per person" rule | Deleting a parent of two children failed | Release dependents in one statement in a BEFORE DELETE trigger ([12](12-lessons-catalog.md)) |
| Local dev saved photos to disk while the DB was shared with production | Story shown on prod with "photo not available" | Environment parity: if the DB is shared, so is file storage — or separate both |
| Two Playwright runs at once | Each run's teardown deleted the other's data; false failures | One test process at a time; unique names per run |
| Slow shared DB during a long run | 6 flaky tests, teardown deadlock | Re-run flaky tests with retries off before concluding; report honestly |
| Agent tried to copy a CLI login token into `.env` | Blocked by the safety layer | Never move credentials without explicit owner request; prefer owner doing it |
| Credentials table ended up in agent memory | Private data in a file that is easy to share | Memory points to `.notes`; never holds passwords |
| Older tests used loose selectors (`svg.first()`) | Any new element early in the DOM broke them | Stable `data-testid`s; new hidden elements go at the end of containers |

---

## 3. What I would do differently next time

1. **Separate dev/staging from production data on day one** (Daycare backlog issue #33). A shared
   database made tests realistic but slowed them, created deadlocks, and forced the local-storage
   workaround. For one-family, decide this before the suite grows.
2. **Run the suite in CI on every PR** so the owner does not wait on a laptop run and the evidence
   is attached to the PR.
3. **Generate TESTS.md and DB types automatically** instead of editing them by hand.
4. **Tag tests** (`@smoke`, `@db`, `@ui`) so the inner loop runs in seconds, the full suite before push.
5. **Keep the instruction file short and current**; move stale history into `docs/` and memory.
   Daycare's CLAUDE.md said "~420 tests, ~15 min" long after it became ~600 / ~29 min.
6. **Write the decision log as ADRs**, not only memory, for decisions others will need (one-family
   already does this well — keep it).

---

## 4. Which files actually helped

| File | Where | What it did |
|---|---|---|
| `CLAUDE.md` | repo root | Security gate, numbered rules, stack, ports, test command — loaded every session |
| Memory index `MEMORY.md` | agent memory folder | One line per memory; loaded every session, so the agent knew what it knew |
| `feedback_*.md` memories | agent memory folder | The owner's standing rules with why / how to apply |
| `project_*.md` memories | agent memory folder | Decisions with dates, PR / migration state, what's live |
| `daycare_e2e_runs.md` memory | agent memory folder | Hard-won test-running rules (one run at a time, keepalive push, selectors) |
| `docs/guides/*.md` | repo | Per-role user guides, updated with every UI change; doubled as acceptance criteria |
| `docs/features/*.md` | repo | Feature specs: rules, data model, limits and *why* (e.g. the 4 MB upload limit) |
| `docs/releases/CHANGELOG.md` | repo | What shipped, newest first, with migrations named |
| `TESTS.md` | repo | Index of every `TC-` test by area; made coverage reviewable |
| `docs/configuration.md` | repo | Every env var, service and setting, without values |
| `docs/lessons-learned.md` | repo | Long-form lessons for humans (key types, RLS) |
| `.env.example` | repo | Every variable with placeholder and comment on where it is used |
| `.githooks/pre-push` | repo | Full suite before push; reminder when code changed without docs |
| `e2e/helpers/*` | repo | Personas, sign-in helpers, a service-role REST helper, test-room factory |
| `e2e/global-teardown.ts` | repo | Purges every `TC-` row and test sign-in account after a run |

See [02-context-files.md](02-context-files.md) for how to set each up.
