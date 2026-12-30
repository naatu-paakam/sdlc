# 04 — Testing with Playwright

Tests are the contract between the owner and the agent: a behaviour without a `TC-` test is not
done. This file covers setup, conventions, safe use of a shared database, and the patterns that
removed flakiness.

---

## 1. Principles

1. **Every behaviour gets a `TC-` test in the same commit** — features, refinements, bug fixes.
2. **Bugs: the test fails first** with the owner's exact symptom, then passes after the fix.
3. **Positive and negative**: "parent sees Invite" *and* "non-parent sees it disabled with a reason".
4. **UI and server**: if the UI blocks something, a test also proves the server refuses it.
5. **A test changes only data it created.** Seeded data is read-only to tests.
6. **One test process at a time** against a shared database.
7. **Full suite green before every push.**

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

### Global teardown

Deletes every `TC-` row in dependency order (children before parents), only inside the test
tenants where possible, and removes test sign-in accounts (otherwise re-registration fails with
"already taken"). Report cleanup failures instead of swallowing them.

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

---

## 7. Running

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
- Killing a run skips teardown: clean `TC-` leftovers afterwards (query and delete).

### Flake policy

Flaky = failed then passed on retry. Don't ignore and don't hide:

1. List them by name in the report and PR.
2. Re-run them with `--retries=0`. If they pass and are unrelated to the diff, say so.
3. If the same test is flaky repeatedly, open a backlog item to fix the test.

---

## 8. Screenshots for the browser check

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

## 9. Pre-push hook

`.githooks/pre-push` (enable with `git config core.hooksPath .githooks`, or an npm `prepare`
script): checks the dev server is up, runs the full suite, blocks only on real failures, purges
`TC-` data, and warns when `src/` changed without `docs/`. Template:
[templates/pre-push.sh](templates/pre-push.sh).
