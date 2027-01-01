# 09 — Deploying on Netlify: previews, production and verification

Every merge to `main` deploys production. Every PR gets a deploy preview. The agent's job is to
prove the preview contains the change before merging, and that production serves it after.

---

## 1. The rules

1. **Few deploys.** Bundle related work in one PR. Don't open a PR only to edit docs — fold doc
   touch-ups (like removing "(in review)") into the next PR.
2. **"Deploy ready" ≠ "live".** A published deploy can be locked; Daycare production sat on a
   three-month-old deploy unnoticed. Always check what the domain actually serves.
3. **Migrations vs deploy order** stated in the PR (additive first; removals after).
4. **Merge only on the owner's request.**

---

## 2. Verify the preview before merging

```bash
U=https://deploy-preview-<PR>--<site>.netlify.app
js=$(curl -s $U/ | grep -o 'assets/index-[^"]*\.js' | head -1)
curl -s "$U/$js" | grep -o "Delete this draft and its photos\|delete-draft-in-editor" | sort | uniq -c
```

- Pick strings unique to the change (user-visible text, a new `data-testid`).
- Icon class names built at runtime (e.g. lucide's `lucide-eye-off`) won't appear — choose another
  string, don't panic.
- New endpoints: call them on the preview (expect 401 without a token, 200 with one).
- Headers (CSP etc.) are only applied on Netlify: check them here, or run a spec with
  `E2E_BASE_URL=$U`.
- The owner can test on a phone using the preview URL (no tunnel to the laptop needed).

## 3. Verify production after merging

```bash
# wait for the production deploy of the merge commit (same polling loop, context "production")
js=$(curl -s https://<domain>/ | grep -o 'assets/index-[^"]*\.js' | head -1); echo $js
curl -s "https://<domain>/$js" | grep -c "<unique string>"
```

Same bundle hash as the preview = same build. Then update local `main`
(`git checkout main && git pull --ff-only`).

---

## 4. Functions

Daycare layout:

```
netlify/
  functions/<name>.ts      # thin handler: method check, Origin check, token, clients → core
  lib/<name>-core.ts       # the rules, shared with the Vite dev middleware (one implementation)
```

- Handler style: `export default async (req: Request) => Response`.
- Shared core means local dev and production behave the same, and tests exercise the real rules.
- Request bodies are capped at about **6 MB**, and binary bodies travel base64-encoded (about a
  third larger) — Daycare caps document uploads at **4 MB** for that reason. Bigger files need direct
  upload to storage with a signed URL (Daycare backlog #35).
- Scheduled functions (weekly cleanup of orphaned files) run only on Netlify; design them to tolerate
  partial failures and log counts.
- **Everything in the functions folder is deployed and public.** Starter templates often include a
  catch-all server (an Express wrapper); if nothing calls it, delete it. Keep an inventory: each
  deployed path, the page or job that calls it, and a production probe ([07](07-security-review.md) §5).

`netlify.toml` essentials:

```toml
[build]
  command = "npm run build"
  publish = "dist"
[build.environment]
  NODE_VERSION = "22"
[[redirects]]
  from = "/api/*"
  to = "/.netlify/functions/:splat"
  status = 200
[[redirects]]
  from = "/*"
  to = "/index.html"
  status = 200
[functions]
  directory = "netlify/functions"
  node_bundler = "esbuild"
```

(one-family uses Supabase Edge Functions for AI and a static SPA on Netlify — same verification
rules apply.)

---

## 5. Blobs and local dev

Netlify Blobs store files (photos, documents) keyed `<tenantId>/<recordId>/…`. Locally there is no
Blobs runtime, so Daycare's dev server wrote files to gitignored folders — but the database was
shared with production, so stories created on localhost referenced photos that production couldn't
find.

The stopgap: local dev routes **real tenants'** files to the live store (needs `NETLIFY_SITE_ID` and
`NETLIFY_AUTH_TOKEN` in `.env`) and keeps **test tenants** local, so e2e runs don't fill live storage.

**Lesson:** environments must agree. Either share database *and* storage, or separate both (a dev
Supabase project + dev Blobs/site). Decide early.

---

## 6. Rollback

- Netlify: "Publish deploy" on the previous production deploy (instant), then fix forward.
- Database: write a forward migration that undoes the change; never edit history.
- Tell the owner what was rolled back and what users may have seen.

---

## 7. After-merge checklist

- [ ] Production deploy for the merge commit is `ready`
- [ ] Production bundle contains the change (or matches the preview hash)
- [ ] New endpoints respond correctly on production
- [ ] For a release: live run of the suite against production, then a leftovers query
      ([04](04-testing-playwright.md) §6)
- [ ] Local `main` updated
- [ ] Memory: PR merged and live, migrations, follow-ups
- [ ] CHANGELOG "(in review)" tag noted to drop in the next PR
