# 02 — Context files: what the agent reads, and where each fact belongs

An agent starts every session knowing nothing. These files are how it knows the rules, the project
and its own history. Getting them right is what lets the owner write short prompts.

---

## 1. Three layers of context

| Layer | Lives in | Audience | Changes | Examples |
|---|---|---|---|---|
| **Instructions** | `AGENTS.md` / `CLAUDE.md` at repo root | Any agent working on the repo | Rarely; by agreement | Security gate, rules, stack, ports, test command |
| **Project knowledge** | `docs/` in the repo | Humans and agents | With every feature | Guides, feature specs, ADRs, CHANGELOG, TESTS.md, configuration |
| **Agent memory** | Agent's memory folder (outside the repo or gitignored) | This agent across sessions | Every session | Owner's preferences, decisions with dates, PR/migration state, gotchas |

Rule of thumb: if a future contributor (human) needs it → `docs/`. If every agent must obey it →
instruction file. If it is this agent's experience or the owner's preference → memory.

---

## 2. The instruction file (`AGENTS.md`, `CLAUDE.md`)

Many agents read `AGENTS.md`; Claude Code reads `CLAUDE.md`. Keep **one canonical file** and make
the other a one-line pointer ("See AGENTS.md") or an identical copy, so they never drift.

**What goes in (keep it to ~1–2 screens):**

1. Security gate (verbatim; see [templates/AGENTS.md.template](templates/AGENTS.md.template)).
2. Numbered rules (test before push, TC- coverage, impact analysis, guides, no credentials in repo,
   theme, one test process at a time).
3. Stack and repo map (where pages, lib, migrations, functions, tests live).
4. Dev server command and **port**; test commands; typecheck command.
5. Environment variables by name (never values) and which are browser-safe.
6. Hard project rules ("no new Express routes", "migrations are forward-only").
7. Pointers to docs (`docs/configuration.md`, guides, ADRs).

**What stays out:** history, long checklists that change weekly, credentials, test account
passwords, personal data, absolute local paths.

**Keep it true.** A stale number ("~420 tests") or wrong port erodes trust in the whole file.
Update it in the same PR as the change.

---

## 3. Project docs (`docs/`)

The Daycare Portal layout, which worked well:

```
docs/
  guides/                 # one per role: school-admin, staff, parent, portal-admin
  features/               # 00-overview … one spec per feature area: rules, data, limits, why
  releases/
    CHANGELOG.md          # what shipped, newest first; migrations named; "(in review)" until merged
    MVP.md, R1.md         # release scope
  design/er-diagram.md    # data model
  configuration.md        # every env var, service, setting, store — names and where, no values
  lessons-learned.md      # long-form lessons for humans
  personas.md             # test personas and what each can do
TESTS.md                  # index of every TC- test, grouped by spec file, with count
CONTRIBUTING.md           # architecture, hosting, how to run
```

one-family already has `docs/adr/` (ADR-001…012) — keep using ADRs for decisions with lasting
consequences (role model, visibility tiers, invite system).

### User guides double as acceptance criteria

Every UI change updates the guide of each affected role, in user words: *"Click a draft to keep
writing, or delete it with the bin icon next to it…"*. The owner reads the guide to know what to
test.

### CHANGELOG entry pattern

```markdown
## 2026-12-29

### Deleting a person frees their check-in code (in review)
- **Bug:** deleting a user failed with *This check-in code is already used* when …
- **Now:** … Migration `20261229000002_deleted_person_frees_code`.
```

Remove "(in review)" in the next PR after merge (don't open a PR just for that).

### TESTS.md pattern

```markdown
# TC- Test Case Index
Auto-generated from e2e/*.spec.ts — 2026-12-29 — 603 test cases

## delete-user
- TC-delete-user-frees-code: deleting a person who is a contact on two children works; …
```

Better: generate it with a script from the test titles (see [templates/](templates/)).

---

## 4. Agent memory

### Structure

```
memory/
  MEMORY.md                      # index: one line per memory, loaded every session
  feedback_hold_push.md          # one fact per file
  feedback_security_gate.md
  project_<feature>.md
  reference_<system>.md
  todo_<item>.md
```

Each file:

```markdown
---
name: hold-push
description: never git push until the owner confirms they have tested
metadata:
  type: feedback        # user | feedback | project | reference
---

Hold every git push until the owner says "push it" or equivalent.

**Why:** the owner browser-tests before code reaches the repo; an untested push wastes PR cycles.
**How to apply:** after changes pass tests, stop and say "ready to test — tell me when to push".
Related: [[test-before-push]]
```

The index line: `- [Hold push](feedback_hold_push.md) — never git push until the owner confirms`

### Types

| Type | Holds | Example |
|---|---|---|
| `user` | Who the owner is, preferences | "Prefers bundled PRs; tests on phone via deploy preview" |
| `feedback` | Corrections and confirmed approaches, with why | Hold push; security gate; user-facing message rules |
| `project` | Decisions (with absolute dates), state of work, constraints | "2026-12-29: deleted person's code is released; entries keep no code" |
| `reference` | Pointers to external systems | "Netlify site name X; Supabase project ref in .notes" |

### Rules that kept memory useful

- **One fact per file**; update the existing file instead of adding a duplicate.
- **Absolute dates**, never "yesterday".
- **Why + how to apply** on every feedback/project memory.
- **Never store secrets or passwords** — point to `.notes`. (Daycare memory once held a credentials
  table; that was a mistake to avoid.)
- **Don't store what the repo already says** (code structure, git history). Store what's non-obvious.
- **Verify before relying**: a memory naming a file or flag reflects when it was written; check it
  still exists.
- **Update state at the end of every merge**: what's live, open branches, applied migrations,
  "(in review)" tags still to drop.
- **"Let's update our learning files"** from the owner = write/refresh memory and lessons now.

### Where memory lives for non-Claude agents

If your agent has no built-in memory, use a gitignored folder at the repo root, e.g.
`.agent/memory/`, with the same structure, and add to the instruction file: *"Read
`.agent/memory/MEMORY.md` at the start of every session and update memory at the end of every task."*
Never commit it (it holds owner preferences and project state that may be private).

---

## 5. `.notes` — the owner's private file

Gitignored. Holds test account passwords, admin sign-ins, anything secret the owner wants the agent
to be able to *point to*. The agent reads values from `.env` at runtime (tests) and never prints them.

---

## 6. Starter set for a new repo

First assess the repo ([adoption/](adoption/README.md)) to see what's missing. Then copy from [templates/](templates/):

- `AGENTS.md.template` → `AGENTS.md` (+ `CLAUDE.md` pointer)
- `memory/MEMORY.md.template` + `memory/memory-entry.template.md`
- `env.example.template` → `.env.example`
- `pre-push.sh` → `.githooks/pre-push` (+ `git config core.hooksPath .githooks`)
- `pr-body.md`, `issue-backlog.md`, `commit-message.md`
- `migration.sql.template`, `dry-run.sql.template`
- `spec.template.ts`
