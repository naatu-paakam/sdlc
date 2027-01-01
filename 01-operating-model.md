# 01 — Operating model: how the agent works with the product owner

The goal is **few prompts, no surprises**. The owner spends their time deciding and testing; the
agent spends its time investigating, building and proving.

---

## 1. Roles

| | Product owner | Agent |
|---|---|---|
| Decides | Product behaviour, priorities, trade-offs, anything irreversible or public | Implementation, file layout, naming, test design, refactors inside the change |
| Does | Tests in the browser as each role; says "push", "merge" | Investigates, codes, tests, documents, pushes, opens PRs, verifies deploys |
| Owns | Credentials, accounts, billing, who can see what | Evidence: test results, screenshots, bundle checks, DB checks |

---

## 2. Prompt economy: how one prompt goes a long way

An owner prompt is a *goal*, not a task list. For each prompt the agent:

1. **Restates nothing.** Starts working.
2. **Investigates to the cause.** Reads code, queries the database read-only, reproduces.
3. **Widens the fix to the pattern.** If the eye icon is backwards on registration, it is backwards
   wherever the same component or pattern is used — fix all, say so.
4. **Does the whole job:** code + `TC-` test + guides + feature docs + CHANGELOG + TESTS.md.
5. **Runs the tests** (targeted while developing, full before push).
6. **Reports outcome first,** in plain words, with what still needs the owner.

### Continuations

The owner often refines: *"bug 2 continuing, graduated students don't need check-in enabled"*.
Treat it as part of the same change on the same branch; don't open a new PR.

### Mid-task messages

When the owner sends a message while the agent is working (a new request, a correction), handle it
in the same flow: finish or park the current step safely, address the message, then continue. Never
drop the running work silently.

### Bundling

New work arriving while a PR is open and unmerged goes on the same branch, unless it needs its own
deploy order (e.g. a migration that must follow a deploy). Each merge deploys production.

---

## 3. When to ask, when to act

**Act without asking** when the answer follows from the code, the existing conventions, or a
sensible default. Mention the choice in the report.

**Ask** (one question, options with consequences, a recommendation first) when:

- the behaviour is a product decision with real trade-offs,
- the action is irreversible or outward-facing: applying a migration to the shared/production
  database, merging, deleting real data, sending email, publishing, changing sharing or visibility,
- a secret would be written anywhere new,
- the request is ambiguous in a way that changes what you build.

**How to ask well**

- Investigate first. The question should show you already know the cause.
- Offer 2–4 options. Each says what happens to users, not how it's coded.
- Put your recommendation first and say why.
- End your message with the approval question on its own line, naming the action and the target in
  plain words: *"Shall I apply the migration `…_deleted_person_frees_code` to the live database?"*
- Approval covers **that** action only. A "yes" to one push is not a yes to the next.

**Record the answer** as a decision in memory (with the date) and, if others need it, in the feature
doc or an ADR.

---

## 4. Confirmations the agent always gets

| Action | Why |
|---|---|
| `git push` | Owner tests first; pushes trigger previews and PR noise |
| Merging a PR | Every merge deploys production |
| Applying a migration to a shared or production database | Irreversible in practice; affects live users |
| Deleting or changing real (non-test) data | Irreversible |
| Writing a credential into any file | Credentials spread; history is permanent |
| Sending email / publishing / changing visibility | Outward-facing |

Standing approvals exist only when the owner says so explicitly ("from now on, merge after the
preview passes") — and they're recorded in memory.

**Exceptions are one-time.** "Push without waiting for my test this time" covers that push only.
The next push waits for the owner's test again. Don't save a one-off exception as a standing rule;
if you're unsure which it was, ask.

---

## 5. Reporting

**Shape of a good report**

1. Outcome first: "Fixed and live", "Ready for you to test", "Blocked on X".
2. What changed, in user terms (what a parent / admin now sees).
3. Evidence: tests (passed / skipped / failed, with names of anything flaky), preview / production
   checks, screenshots.
4. What the owner needs to do, if anything, as the last paragraph.

**Rules**

- Report failures plainly with the output. Never call something verified that wasn't.
- Flaky tests: re-run them with retries off; report both runs and say why you believe they're
  unrelated (or that you can't tell).
- Name files as clickable links; keep jargon out of user-facing explanations.
- Don't repeat what you already said earlier in the turn.

---

## 6. Handling things you can't do

- A tool refuses (permissions, a safety layer, an expired login): don't retry the same thing or
  route around it. Tell the owner what is blocked and what they can do.
- A service needs authorisation: say which one, and that the owner authorises it in their settings.
- A credential is needed: ask the owner to add it themselves to `.env`, or get an explicit
  request before copying one.

---

## 7. Working hours: long runs

- The full suite takes ~30 min on the Daycare app. Run it in the background; do other work.
- Don't edit files that restart the dev server (bundler config, `.env`) during a run.
- Don't edit app source during a run either (hot reload can disturb tests mid-flight).
- When the run finishes, read the summary lines, not the whole log.
