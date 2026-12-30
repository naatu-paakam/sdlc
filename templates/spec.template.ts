/**
 * <Area>: <what this spec guarantees, in one sentence>.
 * Throwaway data is named TC-… / tc-…@test.com and removed here and by global teardown.
 * Template from ~/NaatuPaakam/SDLC/templates/spec.template.ts — rename to e2e/<area>.spec.ts.
 */
import { test, expect, type APIRequestContext } from "@playwright/test";
import { loginAsAdmin } from "./helpers/auth";
import * as SB from "./helpers/supabase-admin";

test.describe.configure({ mode: "serial" });   // only if tests share state in order

const TEST_TENANT_ID = process.env.TEST_TENANT_ID ?? "<test tenant uuid>";  // a protected test school/family
const BASE = process.env.E2E_BASE_URL ?? "http://localhost:<port>";
const RUN = Date.now().toString(36);          // unique per run: reruns never collide

// ── UI behaviour: positive and negative ────────────────────────────────────────
test("TC-<area>-<behaviour>: <plain sentence of what must be true>", async ({ page }) => {
  let nativeDialog = false;
  page.on("dialog", d => { nativeDialog = true; void d.dismiss(); });   // confirmations must be in-page

  // Arrange: create only what this test needs, in the test tenant
  const row = await SB.insert("<table>", { tenant_id: TEST_TENANT_ID, name: `TC-<thing> ${RUN}` });
  try {
    await loginAsAdmin(page);
    await page.goto("/<page>");

    // Act
    const item = page.getByTestId("<row-testid>").filter({ hasText: `TC-<thing> ${RUN}` });
    await item.getByTestId("<action-testid>").click();
    await expect(item.getByTestId("<confirm-testid>")).toContainText("<what is lost>");
    await item.getByRole("button", { name: "Cancel", exact: true }).click();   // negative path
    await expect(item).toBeVisible();
    await item.getByTestId("<action-testid>").click();
    await item.getByTestId("<confirm-yes-testid>").click();

    // Assert the UI…
    await expect(page.getByTestId("<row-testid>").filter({ hasText: `TC-<thing> ${RUN}` })).toHaveCount(0);
    // …and the database (wait for the final state; don't trust a vanished button)
    await expect.poll(async () => SB.select("<table>", `id=eq.${row.id}&select=id`)).toEqual([]);
    expect(nativeDialog).toBe(false);
  } finally {
    await SB.remove("<table>", `id=eq.${row.id}`);   // idempotent cleanup
  }
});

// ── Server rule: the UI is not the security boundary ────────────────────────────
const call = (request: APIRequestContext, jwt: string | null, body: unknown) =>
  request.post("/api/<endpoint>", {
    headers: { Origin: BASE, ...(jwt ? { Authorization: `Bearer ${jwt}` } : {}) }, data: body,
  });

test("TC-<area>-api-rules: only <role> may <action>; bad input is refused", async ({ request }) => {
  const admin = (await SB.passwordGrant("<admin test email>", process.env.TEST_PASSWORD ?? ""))!;
  const member = (await SB.passwordGrant("<member test email>", process.env.TEST_PASSWORD ?? ""))!;
  expect((await call(request, null, {})).status()).toBe(401);            // no token
  expect((await call(request, member, { id: "x" })).status()).toBe(403); // wrong role
  expect((await call(request, admin, { id: "not-a-uuid" })).status()).toBe(400);
  // happy path last, with its own throwaway data
});

// ── Bug regression: must fail before the fix with the owner's exact symptom ─────
test("TC-<area>-<bug>: <the scenario that used to fail> now <works / is refused clearly>", async ({ request }) => {
  // Reproduce the owner's exact setup (e.g. a parent linked to TWO children), then act and assert.
});
