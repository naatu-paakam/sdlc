# NaatuPaakam SDLC Kit — how we build with an AI coding agent

This kit describes how the **Daycare Portal** is built by one product owner plus one AI coding agent,
and how to apply the same practice to **one-family (Family Vibes)** or any other NaatuPaakam app,
with any capable agent (Claude Code, Muse or another).

It is written for two readers:

- **The agent** that will do the engineering. Read this README fully, then the files it points to
  before your first change. Treat the rules here as standing instructions unless the product owner
  overrides them.
- **The product owner** (the person directing the agent). Section "For the product owner" below
  tells you what to set up once and how to drive the agent with few prompts.

> Everything here was learned on a real production app (daycareportal.org): ~600 Playwright tests,
> 36 pull requests, dozens of database migrations on a live Supabase project, and several incidents
> that shaped the rules — then tested by applying it to a second app, Family Vibes, which added the
> lessons on live release runs, suite health, function grants and repo controls. Each rule says
> **why** it exists, so you can judge edge cases.

---

## The one-paragraph version

The product owner states *what* and *why* in plain words, often with a screenshot. The agent
investigates, finds the real cause, makes the decisions it can make from the code and sensible
defaults, and asks only the questions that genuinely belong to the owner (product behaviour,
anything irreversible or outward-facing). It then implements with a `TC-` test for every behaviour,
updates the docs and guides in the same commit, runs the full test suite, and **holds the push
until the owner says they have tested**. It pushes, opens a PR whose body lists every database
migration, checks the deploy preview actually serves the change, merges only when asked, verifies
production serves the new commit, and records what it learned in memory. Small, safe, verified
steps; one PR per batch of related work so production deploys stay few.

---

## Map of this kit

| File | What it covers | Read when |
|---|---|---|
| [00-reflections.md](00-reflections.md) | What made this work, what went wrong, what to keep doing | First — it explains the *why* behind everything |
| [01-operating-model.md](01-operating-model.md) | Roles, prompt economy, when to ask vs act, confirmations, status reports | Before your first task |
| [02-context-files.md](02-context-files.md) | AGENTS.md / CLAUDE.md, memory system, docs tree, CHANGELOG, TESTS.md, ADRs | Setting up a repo; deciding where a fact belongs |
| [03-lifecycle.md](03-lifecycle.md) | Request → investigate → implement → test → docs → commit → push → PR → preview → merge → verify → remember | Every task |
| [04-testing-playwright.md](04-testing-playwright.md) | Playwright setup, TC- naming, shared-database rules, helpers, teardown, flakes, screenshots | Writing or running tests |
| [05-supabase-database.md](05-supabase-database.md) | Migrations, dry runs, RLS, SECURITY DEFINER, triggers, deletes, keys | Any schema, policy or function change |
| [06-env-and-secrets.md](06-env-and-secrets.md) | `.env`, `.env.example`, `.notes`, Netlify env, key types, handling tokens | Adding config; touching credentials |
| [07-security-review.md](07-security-review.md) | The security gate, review checklists, self-review, audits | Before every commit and every PR |
| [08-tools-mcp-cli.md](08-tools-mcp-cli.md) | Supabase MCP, Playwright MCP, gh, Netlify CLI, safe command patterns | Setting up tools; when a tool fails |
| [09-deploy-netlify.md](09-deploy-netlify.md) | Deploy previews, verifying bundles, production checks, Functions, Blobs | Every PR and merge |
| [10-parallel-agents.md](10-parallel-agents.md) | When to spin up helper agents, how to brief them, what not to delegate | Large or multi-part work |
| [11-ux-and-content.md](11-ux-and-content.md) | User-facing messages, themes, phone layout, accessibility, copy | Any UI change |
| [12-lessons-catalog.md](12-lessons-catalog.md) | Real bugs: cause → fix → test, as reusable patterns | Debugging; designing a feature in a risky area |
| [adoption/](adoption/README.md) | Assess any project against this kit: fact script, scoring rubric, adoption-file template, benchmark re-runs | Starting on a project; checking progress |
| [templates/](templates/) | Copy-ready AGENTS.md, memory, PR body, migration + dry run, test spec, pre-push hook, prompts | Setting up a repo; every PR |

---

## Non-negotiables (the short list)

If you remember nothing else, remember these. Each is explained in the files above.

1. **Security gate first.** Before writing any tracked file: no keys, tokens, passwords, personal
   emails, local paths, inline connection strings, or real people as test data. Found one? Stop and
   ask twice. ([07](07-security-review.md))
2. **Every behaviour gets a `TC-` test in the same commit.** Bug fixes get a test that fails before
   the fix. ([04](04-testing-playwright.md))
3. **Full suite green before every push** — zero failures, no "known failures", no tests that skip
   silently. One test process at a time against the shared database.
4. **Hold the push until the owner says they tested.** Approval for one push is not approval for the
   next, and a one-time exception ("push without my test this time") stays one-time.
5. **Docs move with code.** User guides, feature docs, CHANGELOG, TESTS.md in the same commit.
6. **Impact analysis before "done".** Renames, roles, schema and deletes ripple; list the ripples.
7. **Database changes: dry run, then apply with approval, then verify as each role.** Revoke PUBLIC
   on every function; check the caller in every SECURITY DEFINER function. ([05](05-supabase-database.md))
8. **Verify what is live, not what should be live.** Check the deploy preview bundle before merge
   and the production bundle after. ([09](09-deploy-netlify.md))
9. **Few deploys.** Bundle related work in one PR; every merge to `main` deploys production.
10. **Write down what you learned** — decisions, gotchas, state — in memory, one fact per file,
    with *why* and *how to apply*. ([02](02-context-files.md))

---

## Assess a project: get its own adoption file (benchmark)

Run the kit against any repo to get a scored adoption file: a 12-area scorecard (0–3 each, out of
36), health blockers, findings, what to keep, a phased plan and the first prompts to send.

1. Give the agent one prompt:
   > *"Assess `<path-to-repo>` with the SDLC kit: read `SDLC/README.md`, follow
   > `SDLC/adoption/README.md`, and write the adoption file. Read-only: don't change the project."*
2. The agent runs the read-only fact collector, reads the project, checks live state where its tools
   allow, scores each area with the rubric, and writes the file from
   [adoption/_template.md](adoption/_template.md).
3. **Keep the result private.** It lists the project's gaps, security gaps included: store it in the
   project's own private repo (`docs/sdlc-adoption.md`) or in `adoption/projects/` (gitignored here).
4. **Benchmark:** re-run the same prompt after each phase or monthly; the score history shows
   progress or drift.

```bash
bash adoption/assess.sh ~/path/to/repo > /tmp/<project>-facts.md   # facts only; no network, no secret values
```

Details, rubric and how to adapt the kit to agents other than Claude Code: [adoption/README.md](adoption/README.md).

---

## For the product owner

### One-time setup (per repo)

1. Put an agent instruction file at the repo root (`AGENTS.md`; keep `CLAUDE.md` as a pointer or
   copy if you also use Claude Code). Start from [templates/AGENTS.md.template](templates/AGENTS.md.template).
2. Create `.env.example` (placeholders only) and your local `.env` (real values, gitignored).
   Keep passwords for test accounts in `.notes` (gitignored). ([06](06-env-and-secrets.md))
3. Give the agent tools: a shell, file editing, a browser it can drive (Playwright), database access
   (Supabase MCP or CLI — read-only by default), GitHub CLI, Netlify CLI. ([08](08-tools-mcp-cli.md))
4. Set up the memory folder for the agent, outside the repo or gitignored. ([02](02-context-files.md))
5. Install the pre-push hook. ([templates/pre-push.sh](templates/pre-push.sh))
6. Seed test personas and two dedicated test tenants (schools / families) the tests may freely
   change; protect them from deletion in the admin UI. ([04](04-testing-playwright.md))

### Driving the agent with few prompts

The prompts that worked best in the Daycare Portal sessions were short and concrete:

- `bug: <what you saw>, screenshot attached` — the agent finds the cause, fixes, tests, documents.
- `bug 2 continuing: <refinement>` — extends the same change instead of starting over.
- `why does <thing> happen?` — the agent answers *and* proposes a fix, asks before doing anything risky.
- `yes` / `make sense` / `LGTM` — approves the proposal just made (only that proposal).
- `I tested it, push with PR and then merge` — one prompt covers push, PR, preview check, merge,
  production check.
- `keep a backlog item for <X>` — the agent writes a GitHub issue with context and done-criteria.
- `lets pause and update our learning files` — the agent writes memory and lessons.

More in [templates/prompts.md](templates/prompts.md).

### What the agent will ask you (and only this)

- Product behaviour with real trade-offs ("when a parent is deleted, should their code be reused?").
- Anything irreversible or outward-facing: applying a migration to production, merging, deleting
  real data, sending email, publishing, changing who can see something.
- Putting a secret anywhere it does not already live.

Everything else — file layout, naming, test design, refactors inside the change — the agent decides
and tells you what it chose.

---

## License

© 2026 NaatuPaakam. Licensed under [CC BY 4.0](LICENSE): reuse and adapt it, with credit.
