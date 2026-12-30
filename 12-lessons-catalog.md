# 12 — Lessons catalog: real bugs as reusable patterns

Each entry: **symptom → cause → fix → test → pattern to remember.** All from the Daycare Portal.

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
