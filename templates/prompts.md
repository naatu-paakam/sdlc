# Prompts that work — for the product owner

Short prompts work because the agent already has the rules (instruction file + memory). Each prompt
below triggers the whole lifecycle in [../03-lifecycle.md](../03-lifecycle.md).

---

## Assessing a project

- *"Assess `<path-to-repo>` with the SDLC kit: read `SDLC/README.md`, follow `SDLC/adoption/README.md`,
  and write the adoption file. Read-only: don't change the project."*
- *"Re-run the adoption assessment for `<project>` and update the score history."*

## Starting a session

- *"Read AGENTS.md and your memory. What's live, what's open, anything I need to do?"*
- *"Continue where we left off."* (The agent reads project state from memory.)

## Bugs

- *"bug: <what you saw>, screenshot attached"*
- *"bug 2, <second issue>"* — the agent keeps both on the same branch.
- *"bug 2 continuing, <refinement>"* — extends the same change.
- *"why does <thing> happen?"* — answer + cause + proposed fix; nothing risky without asking.

## Features and changes

- *"in <page>, can <X> come first / load only <Y> by default"*
- *"<feature idea>. Ask me what you need, then build it with tests and docs."*
- *"apply known best practices"* — the agent picks the conventional approach and says which.

## Decisions

- *"yes"* / *"make sense"* / *"LGTM"* — approves **the proposal just made**, nothing more.
- Answer the agent's option question in your own words; it records the decision with the date.

## Testing and shipping

- *"I tested it, push and open a PR"*
- *"I tested it, push with PR and then merge"* — push → PR (migrations listed) → preview check →
  merge → production check → memory.
- *"merge it once it's raised"*
- *"lets deploy"* — same as merge, after the checks.
- *"hold, I'll test on my phone"* — the agent waits; test on the deploy preview URL.

## Backlog and docs

- *"keep a backlog item for <X>"* — a GitHub issue with problem, why, options, done-when.
- *"write <limit/decision> as backlog"*
- *"is <section A> the same as <section B>?"* — an explanation, no code.

## Memory and learning

- *"lets pause and update our learning files"* — memory, lessons, project state refreshed.
- *"remember: <preference>"* / *"from now on <rule>"* — saved as a standing rule (with why).

## Environment

- *"update the .env file then"* — explicit request; the agent adds values without printing them and
  verifies with a read-only call.
- *"is this my Mac's IP <url>?"* — the agent explains; no public tunnels to the dev server.

---

## Prompts to avoid (or expand)

| Instead of | Say | Why |
|---|---|---|
| "fix everything" | "bug: …" one at a time, or a list | Each item gets a cause, a test and a doc line |
| "push" (untested) | "I tested it, push" | The agent holds pushes until you confirm testing |
| "do it" after several proposals | "yes to the migration, not the rename" | Approval covers only what you name |
| Pasting a password | "it's in .notes" | Secrets never go through chat |
