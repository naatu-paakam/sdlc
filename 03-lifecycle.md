# 03 — Lifecycle: from a one-line request to verified in production

Every task follows the same path. Stages can be short, but none is skipped. Each stage ends with a
**gate** — the thing that must be true before moving on.

```
 Request ─► Investigate ─► Decide ─► Branch ─► Implement + TC- test ─► Docs ─► Targeted tests
    ─► Commit ─► Browser check ─► Full suite ─► Owner tests ─► Push ─► PR ─► Preview check
    ─► Merge (when asked) ─► Production check ─► Memory
```

---

## Stage 1 — Request

Usually one sentence and a screenshot. Read the screenshot carefully: URL, role shown in the
sidebar, exact error text, which school/family is active.

**Gate:** you can say in one line what is wrong or wanted.

## Stage 2 — Investigate

- Search for the exact user-visible string (`grep -rn "already used" src netlify supabase`).
- Read the code path end to end: UI → API/function → database function / trigger / policy.
- Query the database **read-only** for the specific case (the user's rows, triggers, FKs, grants).
- Reproduce: write the `TC-` test first when practical and watch it fail with the owner's error.

**Gate:** you know the cause and every place the same pattern appears.

Example (real): "Couldn't delete this user: This check-in code is already used." → grep finds the
message in a uniqueness trigger → query shows the user has two contact entries with the same code
and the FK is `ON DELETE SET NULL` → the FK unlinks rows one by one, the first unlinked row clashes
with the second → cause found, no code changed yet.

## Stage 3 — Decide

- If the fix follows from the code and conventions: decide, note it.
- If it's a product choice: ask one question with options and a recommendation
  ([01](01-operating-model.md)). Record the answer in memory with the date.

**Gate:** you know exactly what to build.

## Stage 4 — Branch

- From up-to-date `main`: `git checkout main && git pull --ff-only && git checkout -b fix/<short-name>`
- Or continue the open, unmerged branch if the work is related (fewer deploys).
- Names: `fix/…`, `feat/…`, `dev/…`, `docs/…`.

## Stage 5 — Implement + test

- Smallest change that fixes the cause everywhere it occurs.
- Server-side enforcement for any rule the UI enforces (the UI is not a security boundary).
  Example: disabling Check In for graduated children in the UI *and* refusing it in the
  `checkin_student` database function.
- Shared components for shared patterns (one `EnrollmentBadge` used on three pages).
- `TC-` test in the same commit: positive and negative, UI and server where both exist.
- Typecheck: `npx tsc --noEmit -p .` — with the test folder included ([04](04-testing-playwright.md) §7).

**Gate:** typecheck clean; the new test passes; it failed before the fix (for bugs), and you kept
the failing output for the PR.

## Stage 6 — Docs (same commit)

Impact analysis checklist — answer each:

- UI label / route / tab renamed? → tests' selectors, guides, feature docs, personas.
- New feature? → TC- tests, guide section per role, feature doc, nav/route, RLS.
- Schema changed? → migration file, types, seed, policies, every query of the table.
- Bug fixed? → regression TC; CHANGELOG entry.
- Role / permission changed? → route guards, persona guides, auth helpers.
- Delete path changed? → what is kept vs removed (decided with owner), orphans, storage files.
- Env var added? → `.env.example`, `docs/configuration.md`, hosting env.

If the ripple list is large or surprising, show it to the owner before applying.

## Stage 7 — Targeted tests

Run the spec files you touched plus neighbours that share data or components. Fix failures.
Check no other test process is running first.

## Stage 8 — Commit

- Security scan of the diff (see [07](07-security-review.md)).
- Stage files **by path** (never `git add -A`; avoids committing `.env`, screenshots, scratch files).
- Message: imperative summary line; body says what was wrong, what's true now, migrations, tests,
  docs. Template: [templates/commit-message.md](templates/commit-message.md).

## Stage 9 — Browser check

Open the changed page as the affected role, do the exact action, take a screenshot, look at it.
Typecheck and tests don't catch layout, wrapping or wrong colours.

Tip: if signing in needs a password, use a temporary test file that reads it from `.env`, take the
screenshot, delete the file — so the password never passes through your tool calls.

## Stage 10 — Full suite

Run the whole suite in the background. Read the summary. For flaky tests, re-run just those with
retries off. Report: passed / skipped / failed / flaky with names.

**Gate:** 0 failed. Not "0 new failures": a suite with known failures hides the next regression
([04](04-testing-playwright.md) §7). A failing test is fixed or deleted (with a backlog issue) in this PR.

## Stage 11 — Owner tests

Tell the owner exactly what to try and where (URL, role). Wait for "tested" / "push".
Never push before this.

## Stage 12 — Push

```bash
SKIP_E2E=1 GIT_SSH_COMMAND="ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=20" \
  git push -u origin <branch>
```

`SKIP_E2E=1` only because you already ran the full suite yourself on this commit (the hook would run
it again); the hook still refuses `main`, scans the pushed commits for secrets and typechecks. Don't
use `--no-verify` — it skips those too. The keepalive avoids SSH idle drops during long hooks.

Before pushing, run the self-review ([07](07-security-review.md) §2). Every finding you fix gets a
`TC-` test in the fix commit.

## Stage 13 — PR

`gh pr create --base main --head <branch> --title "…" --body-file pr.md`

The body ([templates/pr-body.md](templates/pr-body.md)) must include:

- What changed, in user terms, per item.
- **Database migrations**: file name, applied DB version, what it does, grants. State whether it is
  already applied and whether it must be applied before or after the deploy.
- Env / config requirements.
- Tests added and the full-suite result (including flaky names).
- Docs updated. Related issues.

Never list unfixed security weaknesses in PR bodies or issues of public repos.

## Stage 14 — Preview check

Wait for the deploy preview (poll the hosting API in one loop). Fetch the preview's HTML, find the
main JS bundle, grep it for strings unique to the change. For new endpoints, call them on the
preview. ([09](09-deploy-netlify.md))

## Stage 15 — Merge (only when the owner asks)

`gh pr merge <n> --merge`

## Stage 16 — Production check

Wait for the production deploy of the merge commit. Fetch production's bundle; confirm it is the
same build as the preview (same bundle hash) or contains the new strings. Update local `main`.

## Stage 17 — Memory

Update project state: PR merged and live, migrations applied with versions, decisions, follow-ups
(e.g. "drop the (in review) tags in the next PR"), backlog issue numbers.

---

## Definition of done

- [ ] Cause fixed everywhere the pattern occurs; rule enforced on the server too
- [ ] `TC-` tests (positive + negative), failed before the fix for bugs
- [ ] Guides, feature docs, CHANGELOG, TESTS.md, configuration updated
- [ ] Security scan clean; files staged by path
- [ ] Screenshot of the changed UI checked
- [ ] Full suite: 0 failed (flaky named and re-run)
- [ ] Owner tested and asked for push
- [ ] PR lists migrations, env changes, tests, docs
- [ ] Preview bundle contains the change
- [ ] Merged on request; production serves the new build
- [ ] Memory updated

---

## A real example, end to end (≈ 6 owner prompts)

1. Owner: *"why deleting an active user is saying this error"* + screenshot.
2. Agent: finds cause (FK set-null row by row vs one-code-per-person trigger), asks what should
   happen to the person's code, with three options.
3. Owner: *"code should get recycled, contact remains without registration, loses both children's
   access"*.
4. Agent: writes the migration (BEFORE DELETE trigger releasing all entries in one statement),
   dry-runs it on production inside a rollback block that actually deletes the user, confirms the
   rollback, writes `TC-delete-user-frees-code` and shows it failing with the owner's error,
   updates the guide and CHANGELOG, asks to apply.
5. Owner: *"yes"* → applied, verified grants and version, targeted tests green, commit, full suite.
6. Owner: *"I can delete now, and tested"* … later *"open a PR and merge"* → push, PR with migration
   listed, preview bundle checked, merged, production verified, memory updated.
