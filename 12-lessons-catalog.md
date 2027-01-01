# 12 — Lessons catalog: real bugs as reusable patterns

Each entry: **symptom → cause → fix → test → pattern to remember.** L1–L19 come from the Daycare
Portal; L20 onwards from applying the kit to a second app, Family Vibes (one-family).

---

### L1. Delete fails: "This check-in code is already used"
- **Symptom:** Portal admin can't delete a parent who is a contact on two children.
- **Cause:** `student_contacts.profile_id … ON DELETE SET NULL`. Postgres unlinks child rows one at a
  time; a trigger allowing a code to repeat only on entries of the same person sees the first
  unlinked row still carrying the code that the second (still linked) row has.
- **Fix:** `BEFORE DELETE` trigger on `profiles` releases all the person's entries in one `UPDATE`
  (unlink, clear code, mark Not signed up). Owner decided: code recycled; contacts stay; access lost.
- **Test:** `TC-delete-user-frees-code` — parent on two children; delete via API; both entries
  unlinked with no code; another contact can take the code. Failed first with the owner's error.
- **Pattern:** FK actions are row-by-row UPDATEs that fire triggers; release dependents in one
  statement before the parent goes.

### L2. Delete fails because a guard trigger forbids the change
- **Cause:** `stories_guard` forbade changing `author_id`; deleting the author set it null → blocked.
- **Fix:** guard allows the null-out by the database; decided keep-vs-delete (published stays with
  blank author; drafts go).
- **Pattern:** when adding a guard trigger, list the FK actions that will touch that column.

### L3. Outage: infinite recursion in RLS
- **Symptom:** every student and room list failed for 36 minutes.
- **Cause:** policy on `room_staff` read `rooms`, policy on `rooms` read `room_staff`.
- **Fix:** SECURITY DEFINER helper for the cross-table lookup.
- **Test:** sweep reading every table as every role, asserting no policy errors.
- **Pattern:** right after any policy change, read everything as everyone.

### L4. Anyone could call admin functions
- **Cause:** Postgres grants EXECUTE to PUBLIC by default.
- **Fix:** revoke from public/anon on every function; explicit grants; caller checks inside.
- **Test:** anon REST calls to each admin RPC expect 401/403.
- **Pattern:** every `create function` is followed by revoke/grant lines.

### L5. Self-promotion to platform admin
- **Cause:** users could update their own profile row, including `role`.
- **Fix:** trigger rejects privilege-column changes unless by an allowed caller.
- **Pattern:** RLS can't compare old vs new; triggers can.

### L6. Deleted people could still sign in
- **Cause:** the browser deleted the profile only; the auth account remained.
- **Fix:** `/api/delete-user` server function deletes profile (via RPC) then auth user; refuses self,
  other platform admins, protected test accounts.
- **Test:** `TC-delete-user-removes-sign-in`, `TC-delete-user-api-rules`.
- **Pattern:** after touching deletes, query for orphan auth users.

### L7. "Photo not available" on production
- **Cause:** story created on localhost; dev server saved the photo to a local folder, but the
  database (and so the story row) was production's.
- **Fix:** route real tenants' files from local dev to the live store; test tenants stay local.
  Backlog: separate dev environment (#33).
- **Test:** `TC-dev-files-routing`, `TC-dev-files-no-token` with in-memory stand-in stores.
- **Pattern:** environments must agree on *all* stateful services.

### L8. Graduated children could be checked in
- **Fix:** UI disables Check In with a reason; the `checkin_student` function refuses check-in unless
  Active (check-out still allowed for a child already in).
- **Test:** UI test (disabled + reason, active enabled) and server test via RPC (refused, no
  attendance row; active → in → graduate → out allowed → in refused).
- **Pattern:** every UI rule has a server twin and a test for each.

### L9. Eye icon showed the action, not the state
- **Fix:** icon = state (crossed while hidden), label = action; applied to every password field and
  the check-in code card.
- **Pattern:** fix the pattern, not the instance — grep for every use of the component/icon.

### L10. Drafts couldn't be deleted
- **Cause:** server allowed it; UI never offered it.
- **Fix:** bin icon per draft + "Delete draft" in the editor; inline confirm; photos removed.
- **Pattern:** for every create, check there's an edit and a delete path in the UI for each role.

### L11. Production stuck on an old deploy
- **Cause:** published deploy locked in Netlify.
- **Fix:** unlock; verification habit.
- **Pattern:** after merge, grep production's bundle for the change.

### L12. Upload size limit
- **Cause:** Netlify function request cap (~6 MB) with base64 encoding → ~4.5 MB real file.
- **Decision:** 4 MB cap, photos shrunk in the browser; bigger files → signed direct upload to
  storage (backlog #35).
- **Pattern:** document *why* a limit exists next to the constant and in the feature doc.

### L13. Tests wiping each other
- **Cause:** two Playwright runs; each teardown purged all `TC-` data.
- **Pattern:** one run at a time; check with `pgrep` first; unique per-run names.

### L14. Flaky tests and teardown deadlock on a slow day
- **What happened:** 6 unrelated tests failed once and passed on retry; teardown hit "deadlock
  detected"; the run took 47 min instead of 29.
- **Response:** re-ran the 6 with retries off (all passed), reported both runs honestly.
- **Pattern:** a shared DB under load produces flakes; separate environments fix the root cause.

### L15. Loose selectors broke when an element was added
- **Cause:** tests used `locator("svg").first()`; a new hidden drawer button came earlier in the DOM.
- **Fix:** `data-testid`s; desktop-hidden elements placed at the end of containers.

### L16. Sign-up broken by bot protection
- **Cause:** Turnstile allowed hostnames lacked the new production domain (error 110200).
- **Pattern:** when the domain changes, update every allow-list: auth redirect URLs, Turnstile,
  CORS, CSP.

### L17. Secret in git history
- **Cause:** service-role key hardcoded in a seed script and a test, 114 commits.
- **Fix:** rotate; move to `.env`; replace browser use with SECURITY DEFINER RPCs.
- **Pattern:** the security gate on every write.

### L18. Agent copied a CLI token into `.env`
- **What happened:** blocked by the safety layer the first time; done later only at the owner's
  explicit request, without printing, verified read-only, with advice to use a scoped token.
- **Pattern:** credentials move only on explicit request.

### L19. Real people in seed data
- **Symptom:** an adoption scan flagged personal email addresses in the seed script.
- **Cause:** the seed data had been typed from a real school: children's and parents' names, a home
  address, a doctor's phone and parents' phone numbers — and the test school in the shared database
  held the same values. A real parent's phone also sat on a test contact.
- **Fix:** made-up people, `@example.com` addresses (never delivered), 555 numbers; the test
  school's records updated to match; product placeholders made generic too.
- **Test:** the seed script may only contain example/test email domains and 555 numbers; the test
  school's contacts are checked the same way.
- **Pattern:** test data is invented, never copied. Name-style gmail addresses belong to someone —
  an "Email invite" to seed data would reach a stranger.

### L20. "Known failures" hid real bugs
- **Symptom:** the suite had long been "green except for the usual ones" (24 tests); every run
  needed a manual diff against the list.
- **Cause:** failures were filed as drift (selectors, timing) and left. When they were finally
  worked through, two were real: a copy-link button silently lost in a refactor, and an admin
  screen built for data its backend function never returned.
- **Fix:** every failing test fixed or deleted in one PR; the two bugs fixed; the pre-push hook now
  blocks on any non-zero exit of the test run.
- **Test:** the fixed tests themselves; the suite has run at zero failures since.
- **Pattern:** zero means zero. A failing test is fixed or deleted in the PR that finds it.

### L21. Tests that passed while testing nothing
- **Symptom:** saving was broken, yet the save tests were green.
- **Cause:** two shapes. `if (!visible) { console.log("skipping"); return; }` when the data a test
  expected wasn't there; and assertions of "no error shown" instead of the saved result.
- **Fix:** each test creates its own data (a throwaway member, its own chain of records); assertions
  check the database row (value, visibility, links) via `expect.poll`.
- **Test:** a spec scan for `if (!…) return;` early exits (now in `adoption/assess.sh`).
- **Pattern:** a test that can't run says *skipped*; a test that runs checks the outcome.

### L22. Teardown reported deletes it didn't make
- **Symptom:** test sign-in accounts piled up for months, while the teardown log said every run
  "deleted N users".
- **Cause:** the helper counted requests sent, and the request deleted the profile only — the
  sign-in account stayed.
- **Fix:** cleanup runs as SQL (`delete … returning`) and reports rows actually removed per table;
  also runs alone as `npm run test:e2e:cleanup`; removes run-created tenants; limits content
  deletes to test markers or rows created since the run started.
- **Test:** after a run, a query for leftovers (test accounts, `TC-` rows, run tenants) returns zero.
- **Pattern:** report what the database says happened, not what you asked for.

### L23. A rate limit users could reset
- **Symptom:** a per-user hourly invite cap could be bypassed.
- **Cause:** it counted invite rows, which the sender can revoke — send the maximum, revoke, repeat.
- **Fix:** count from an append-only log the sender can't write to or delete, serialised per user
  with `pg_advisory_xact_lock`.
- **Test:** send to the cap, revoke all, the next send is still refused with the cap message.
- **Pattern:** caps count facts users can't erase. Ask what the rule *means* vs what it *counts*.

### L24. Tightening function grants: the RLS helper trap
- **Situation:** closing functions that every role could execute, with a blanket revoke and
  per-function grants back.
- **Trap:** helpers called *inside* RLS policies run for signed-out visitors too. Revoking `anon`
  from them turns every signed-out read of those tables into an error — public pages break.
- **Fix:** keep `anon` on the caller-only helpers (they answer about `auth.uid()` only and change
  nothing); everything else granted per role; default privileges closed for future functions.
  Dry-run summary listed exactly which functions `anon` could still run.
- **Test:** role sweep (signed out / member / admin / internal-only) written failing before the
  migration, plus an audit of `has_function_privilege` against the intended list.
- **Pattern:** before revoking, list the functions your policies call.

### L25. A deployed server nobody used
- **Symptom:** production carried Dependabot alerts for a web framework the app didn't use.
- **Cause:** the starter template shipped an Express wrapper as a serverless function; it was
  deployed, parsed request bodies for anyone, and pulled its dependencies into production.
- **Fix:** probed every deployed function path, named the caller of each, deleted the one with none
  (code, config, dependencies), probed again.
- **Test:** the path returns 404 on production; those dependency alerts closed.
- **Pattern:** inventory what is deployed, not what you think you wrote.

---

## Patterns at a glance

1. Fix the pattern, not the instance.
2. Every UI rule has a server twin.
3. Reproduce with a failing test before fixing.
4. FK actions fire triggers; set-null is row by row.
5. Read every table as every role after policy changes.
6. Revoke PUBLIC on every function.
7. Environments agree on all stateful services.
8. Verify the live bundle.
9. One test run at a time.
10. Credentials move only on explicit request; never printed.
11. Test data is invented, never copied from real people.
12. Zero failures means zero; no known-failing tests.
13. A test creates its own data and checks the outcome in the database.
14. Report what the database says happened.
15. Caps count facts users can't erase.
16. Before revoking, list the functions your policies call.
17. Inventory what is deployed.
