# 04 — Testing with Playwright

Tests are the contract between the owner and the agent: a behaviour without a `TC-` test is not
done. This file covers setup, conventions, safe use of a shared database, and the patterns that
removed flakiness.

---

## 1. Principles

1. **Every behaviour gets a `TC-` test in the same commit** — features, refinements, bug fixes.
2. **Bugs: the test fails first** with the owner's exact symptom, then passes after the fix — and
   you record that it failed (the run output or a line in the PR). Security and permission tests
   especially: write them before applying the fix.
3. **Positive and negative**: "parent sees Invite" *and* "non-parent sees it disabled with a reason".
4. **UI and server**: if the UI blocks something, a test also proves the server refuses it.
5. **A test changes only data it created.** Seeded data is read-only to tests.
6. **One test process at a time** against a shared database.
7. **Full suite green before every push.** Green means zero failures — there are no "known
   failures" (§7).
8. **A test always exercises its behaviour** — it creates what it needs instead of skipping (§7).
9. **Assert the outcome, not the absence of an error** — check the row, not the toast (§7).
10. **Review findings become tests.** Every finding from a code or security review gets a `TC-`
    test in the commit that fixes it, so the finding can't come back.

---

## 2. Setup

```bash
npm i -D @playwright/test dotenv
npx playwright install chromium
```

`playwright.config.ts` (Daycare pattern, trimmed):

```ts
import { defineConfig, devices } from "@playwright/test";
import { config as loadDotenv } from "dotenv";
loadDotenv(); // test passwords and keys come from .env, never from files in the repo

// E2E_BASE_URL lets the same specs run against a deploy preview (real headers, real functions)
const BASE_URL = process.env.E2E_BASE_URL ?? "http://localhost:5174";

export default defineConfig({
  testDir: "./e2e",
  globalTeardown: "./e2e/global-teardown.ts",
  timeout: 30_000,
  expect: { timeout: 10_000 },
  fullyParallel: false,
  workers: 2,            // low: shared auth/DB; more workers = more contention
  retries: 2,            // flaky tests are reported as "flaky", not hidden
  use: { baseURL: BASE_URL, screenshot: "only-on-failure", trace: "on-first-retry" },
  projects: [{ name: "chromium", use: { ...devices["Desktop Chrome"] } }],
  webServer: process.env.E2E_BASE_URL ? undefined : {
    command: "npm run dev", url: BASE_URL, reuseExistingServer: true, timeout: 60_000,
  },
});
```

**Port must match the dev server.** A mismatch fails every test; `adoption/assess.sh` checks it.

### Sign in once (one-family's good pattern)

one-family uses a `setup` project that signs in and saves `storageState`, and test projects depend
on it. That's faster than signing in per test. Keep per-role helpers for tests that need a
different role:

```ts
// e2e/helpers/auth.ts
async function loginAs(page: Page, email: string, password: string) {
  await page.goto("/login");
  await page.fill('input[type="email"]', email);
  await page.fill('input[type="password"]', password);
  await page.click('button[type="submit"]');
  await page.waitForURL(u => !u.toString().includes("/login"), { timeout: 15_000 });
}
export const loginAsAdmin = (p: Page) => loginAs(p, "admin@example.test", process.env.TEST_PASSWORD ?? "");
```

Persona emails are test addresses (not real people); passwords always from `.env`.

---

## 3. Test data on a shared database

Daycare's tests ran against the production Supabase project. That gave realistic results but
demanded discipline. (Prefer a separate dev/staging project — see [00](00-reflections.md) §3 — but
the rules below still apply to any shared environment.)

### Dedicated test tenants

- Two seeded test tenants (Daycare: "Test Joy Family", "Test Sunshine school"; one-family:
  "Test Family A/B" created in `global-setup.ts`).
- Protected by name in the admin UI and server (can't be deleted; shown as **Kept for tests**).
  Keep the protected lists in sync between UI and server.
- Seeded persona accounts are protected the same way.

### Seed data is fiction

Seeded people are invented: fake names, `@example.com` emails, 555-01xx phone numbers, made-up
addresses. Never copy real families, staff or doctors into seeds or test tenants — and add a test that
scans the seed for non-example email domains and non-555 numbers ([12](12-lessons-catalog.md) L19).

### Throwaway data

- Everything a test creates is named with a `TC-` prefix (students `TC-Badge`, rooms `TC-Room…`,
  contacts `TestContact TC-…`, accounts `tc-del-<tag>-<run>@test.com`).
- Add a per-run suffix (`Date.now().toString(36)`) so reruns don't collide.
- Clean up in the test (`finally` or at the end), **and** in global teardown as a safety net.

### Global teardown that verifies itself

Deletes every `TC-` row in dependency order (children before parents), only inside the test
tenants where possible, and removes test sign-in accounts (otherwise re-registration fails with
"already taken"). Report cleanup failures instead of swallowing them.

**Why the extra rules below:** on Family Vibes a helper reported "deleted N users" by counting the
requests it sent. It was deleting profiles only; the sign-in accounts piled up for months unnoticed
([12](12-lessons-catalog.md) L22).

- **Count from the database, not from requests.** Use `delete … returning id` and report the number
  of rows that actually went, per table.
- **Run cleanup as SQL** with the server key (or a service-role RPC), not by signing in as a test
  user: it needs no session and still works when the test account is throttled.
- **One command for interrupted runs:** `npm run test:e2e:cleanup` runs the same cleanup on its own.
  A killed run skips teardown; this is how you recover.
- **Delete test tenants too** (the ones a run created, not the protected seeded ones), or they
  accumulate one per run.
- **Limit content deletes** to test markers (`TC-` titles) or rows created since the run started
  (record the start time in global setup). The test account may own other data that must survive.
- **Prove it after a run:** query for leftovers (`TC-` rows, test sign-in accounts, run tenants) and
  expect zero.

```ts
// e2e/cleanup.ts — shared by globalTeardown and `npm run test:e2e:cleanup`
const counts: Record<string, number> = {};
for (const sql of CLEANUP_STATEMENTS) {            // children before parents; each ends in `returning id`
  const rows = await runSql(sql);                   // server key from .env, never printed
  counts[tableOf(sql)] = rows.length;
}
console.log("Cleanup removed:", counts);            // what the database says, not what we asked for
```

### Service-role helper for setup and assertions

Use raw REST (`fetch`) with the secret key from `.env` — the JS client can crash in Node on browser
APIs. Pattern:

```ts
const headers = { "Content-Type": "application/json", apikey: KEY, Authorization: `Bearer ${KEY}`,
                  Prefer: "return=representation" };
export async function select(table: string, filter: string) { /* GET /rest/v1/<table>?<filter> */ }
export async function insert(table: string, data: object)   { /* POST */ }
export async function update(table: string, filter: string, data: object) { /* PATCH */ }
export async function remove(table: string, filter: string) { /* DELETE */ }
export async function rpc(fn: string, params: object) {
  // void functions return 204 / empty body: don't assume JSON
}
export async function passwordGrant(email: string, password: string) { /* returns access token or null */ }
```

---

## 4. Naming and the index

- Title: `TC-<area>-<behaviour>: <plain sentence of what must be true>`
  e.g. `TC-delete-user-frees-code: deleting a person who is a contact on two children works; both
  entries stay as Not signed up with no code, and their code is free for someone else`
- The sentence is the spec. The owner can read TESTS.md as a list of guarantees.
- Update `TESTS.md` (count + line) in the same commit. Better: generate it (script in
  [templates/](templates/)).

---

## 5. Patterns that prevent flakiness

| Problem | Pattern |
|---|---|
| `isVisible()` / `count()` don't wait | Use `await expect(locator).toBeVisible()` / `toHaveCount(n)` |
| Button relabels while saving ("Saving…"), so "button gone" passes instantly | Wait for the **database** state: `await expect.poll(() => SB.select(...)).toEqual(...)` |
| Delete-then-insert UIs (regenerate link) | Poll for the final state (exactly one new row) |
| `getByRole({ name: "Delete School" })` also matches "Delete school" rows | `exact: true` |
| Loose selectors like `locator("svg").first()` break when any element is added | `data-testid` on interactive elements; put desktop-hidden extras at the end of containers |
| A destructive RPC in a UI test could hit real data if a URL changes | Mock with `page.route(/regex/, …)` so a mismatch can't reach the real endpoint |
| Many sign-ins in a row trip sign-in throttling | Reuse sessions; if "Too many attempts", wait — it's not a product failure |
| `--repeat-each` reuses fixed IDs | Expect collisions by design; use per-run names |
| Native `confirm()` dialogs | Product rule: confirmations are inside the page; tests assert no native dialog appeared |

```ts
let nativeDialog = false;
page.on("dialog", d => { nativeDialog = true; void d.dismiss(); });
// … exercise the delete …
expect(nativeDialog).toBe(false);
```

---

## 6. Kinds of tests worth having

- **UI journeys** per role (sign in → do the thing → see the outcome).
- **API tests** with `request.post("/api/…")` covering auth rules: 401 without token, 403 wrong role,
  400 bad input, 200 happy path, 404 not found. Example: `TC-delete-user-api-rules`.
- **Database rule tests** with the service role or a user token via REST: e.g. the server refuses a
  check-in for a graduated child and records no attendance.
- **Security sweeps**: read every table as each role and assert no policy errors (catches RLS
  recursion — the 36-minute outage).
- **Unit-ish tests** for pure helpers inside Playwright (no browser) when cheap.
- **Phone layout**: a separate spec at 360–390 px asserting no sideways scroll on every page.
- **Preview runs**: `E2E_BASE_URL=https://deploy-preview-N--site.netlify.app npx playwright test e2e/<spec>`
  to check headers/functions that the dev server doesn't apply.
- **Live release run**: the whole suite against production after a release (below).
- **Permission audit**: a test that reads `has_function_privilege` for each role and compares it
  with the intended list ([05](05-supabase-database.md) §2), next to a role sweep that calls the
  functions as signed out / member / admin.

### Live release run

The dev server is not production: headers, functions, redirects, real AI and storage providers only
exist on the deployed site. After a release (or before one, on the preview), run the suite there.

1. **Configurable base URL** — `E2E_BASE_URL` in `playwright.config.ts` (§2), no `webServer` when set.
2. **One script**: `"test:e2e:live": "E2E_BASE_URL=https://<production-domain> playwright test"`.
3. **Skip per test, not per file,** and only what can't run on a deployed site: a fake AI provider,
   a dev-only storage bucket, anything that would send email to a real address. Say why in the skip:
   ```ts
   const LIVE = !!process.env.E2E_BASE_URL;
   test.skip(LIVE, "uses the fake AI provider, which only the dev server has");
   ```
4. **One real smoke test for each paid API** (one AI call, one upload) that runs **only** live —
   the fakes prove your code, this proves the provider, the key and the plan.
5. **After the run, query the database** for leftovers (teardown rules in §3). A live run writes to
   production; proving nothing stayed behind is part of the run.

Same rules as any run: one at a time, the owner agrees first (it touches production), report
passed / skipped / failed / flaky.

---

## 7. Suite health: no known failures, no silent passes

### No known-failing tests

A suite that is "green except for the usual N" hides regressions: every run needs a manual diff
against the list, and some of the "drift" is real. On Family Vibes, when the long-standing failures
were finally fixed, several turned out to be real bugs — a feature silently lost in a refactor, and a
UI built for data its backend function never returned ([12](12-lessons-catalog.md) L20, L21).

- **Rule:** fix or delete a failing test in the PR that finds it. If it can't be fixed now, delete it
  and open a backlog issue that names the behaviour — a deleted test is honest, a red one is noise.
- **Default reading:** any failure is a regression until shown otherwise.

### No silent-pass tests

```ts
// ❌ passes while testing nothing whenever the data isn't there
if (!(await page.getByTestId("member-card").isVisible())) { console.log("skipping"); return; }
```

Create what the test needs (a throwaway member, its own tree or chain of records, its own story)
so the behaviour is exercised on every run. If something genuinely can't run in an environment, use
`test.skip(condition, "reason")` so it is *reported* as skipped, never as passed.

### Assert the outcome, not the absence of an error

"Save didn't show an error" passed on Family Vibes while saves were broken. Check the result where it
lives: the row in the database (the value, its visibility, its links), then the page showing it.

```ts
await page.getByRole("button", { name: "Save" }).click();
await expect.poll(() => SB.select("posts", `title=eq.${title}`))
  .toEqual([expect.objectContaining({ visibility: "members", parent_id: parentId })]);
```

### Typecheck the tests

A `tsconfig.json` whose `include` lists only app folders lets broken imports in `e2e/` through to
run time, where they show up as a confusing mass failure. Either add `e2e/**/*` to `include` or give
the tests their own `e2e/tsconfig.json` and run `tsc --noEmit -p e2e` in the pre-push hook.

Also scope the unit-test runner so it doesn't pick up Playwright specs:

```ts
// vitest.config.ts
export default defineConfig({ test: { include: ["src/**/*.test.{ts,tsx}"] } });
```

---

## 8. Running

```bash
pgrep -f "playwright test" && echo "ANOTHER RUN IS ACTIVE — wait"    # one process at a time
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:5174/          # right server up?
npx playwright test e2e/stories.spec.ts --retries=0 --reporter=line       # targeted, no retries
npx playwright test --reporter=line > full.log 2>&1                        # full, in background
grep -E "^\s+[0-9]+ (passed|failed|skipped|flaky)" full.log                # summary only
npx playwright test e2e/a.spec.ts -g "TC-x|TC-y" --retries=0              # re-run flaky ones
```

- Make sure the dev server on the test port is serving **this** checkout/branch.
- Don't edit bundler config, `.env` or app source during a run.
- Killing a run skips teardown: run `npm run test:e2e:cleanup`, then query for leftovers.

### Flake policy

Flaky = failed then passed on retry. Don't ignore and don't hide:

1. List them by name in the report and PR.
2. Re-run them with `--retries=0`. If they pass and are unrelated to the diff, say so.
3. If the same test is flaky repeatedly, open a backlog item to fix the test.

---

## 9. Screenshots for the browser check

A temporary spec is the safest way to screenshot a signed-in page:

```ts
// e2e/zz-shot.tmp.spec.ts — delete after use; never commit
import { test } from "@playwright/test";
import { loginAsAdmin } from "./helpers/auth";
test("shot", async ({ page }) => {
  await loginAsAdmin(page);                 // password read from .env inside the helper
  await page.goto("/stories");
  await page.getByTestId("drafts-list").screenshot({ path: "<gitignored-folder>/drafts.png" });
});
```

Save screenshots to a gitignored folder, look at them, then delete the spec.

---

## 10. Pre-push hook

`.githooks/pre-push` (enable with `git config core.hooksPath .githooks`, or an npm `prepare`
script so `npm install` does it). In order:

1. **Refuses pushes to `main`** — every `main` commit deploys production; on a plan without branch
   protection this hook is the guard ([07](07-security-review.md) §5).
2. **Secret scan of the commits being pushed** (not just the working tree).
3. **Typecheck**, tests included (§7).
4. **Full suite** against the dev server, one run at a time; **any non-zero exit blocks** — failures,
   but also global-setup errors, compile errors and interrupted runs.
5. Reminder when code changed without docs.

Already ran the full suite on this exact commit? `SKIP_E2E=1 git push` skips step 4 only and says
so; steps 1–3 still run. Don't use `--no-verify`: it skips the `main` guard and the secret scan too.
Template: [templates/pre-push.sh](templates/pre-push.sh).
