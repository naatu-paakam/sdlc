# 06 — Environment variables and secrets

Secrets leak through four doors: committed files, the browser bundle, logs/tool output, and copies
made "for convenience". This file closes each one.

---

## 1. Where each kind of value lives

| Value | Lives in | Never in |
|---|---|---|
| Browser-safe config (Supabase URL, publishable key) | `.env` as `VITE_…`; hosting env | — (it ships to every browser, by design) |
| Server secrets (Supabase secret key, email API key, AI provider keys) | `.env` **without** `VITE_`; hosting env scoped to functions; or Supabase Edge Function secrets | Any `VITE_` variable; the repo; logs |
| Test account passwords | `.env` (read by tests) and `.notes` (owner's reference) | Repo files, docs, PR bodies, agent memory |
| Owner's private notes (admin sign-ins, account details) | `.notes` | Anywhere tracked |
| Placeholders and documentation of every variable | `.env.example` (tracked) | Real values |

`.gitignore` must include: `.env`, `.env.local`, `.notes`, `.agent/`, screenshot/test output
folders, local storage folders.

---

## 2. `.env.example` — document every variable

Each variable gets a placeholder and a comment saying **who reads it, where it's set in
production, and whether it's browser-visible**. Daycare example (abridged):

```bash
# Supabase — Settings → API
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=your-publishable-key

# Secret key — used only by the local dev server middleware, which mirrors the Netlify functions;
# no site code reads it. On Netlify it's SUPABASE_SECRET_KEY (functions only, no VITE_ prefix).
VITE_SUPABASE_SECRET_KEY=your-secret-key-here

# Test account passwords (dev/seed only)
VITE_TEST_PASSWORD=your-test-password
# No VITE_ prefix: never bundled
TEST_REG_PASSWORD=your-registration-test-password

# Optional: Resend key so Email invite works on localhost. On Netlify: RESEND_API_KEY (functions scope)
RESEND_API_KEY=

# Local dev only — never on Netlify: lets e2e request the fake AI provider
AI_ALLOW_FAKE=1

# NETLIFY_SITE_ID=your-netlify-site-id          (Site configuration → Site ID)
# NETLIFY_AUTH_TOKEN=your-netlify-access-token  (User settings → Applications → Personal access tokens)
```

> Caution about `VITE_` on secrets: Vite only bundles `VITE_` variables that **site code** imports.
> Daycare's `VITE_SUPABASE_SECRET_KEY` is read only by the dev-server middleware and tests, never by
> site code. Safer convention for new projects: no `VITE_` prefix on any secret, ever.

Update `.env.example` **and** `docs/configuration.md` in the same commit that adds a variable.

---

## 3. The browser bundle check

After any change to config usage, grep the built bundle for secret prefixes:

```bash
npm run build
grep -rEo "sb_secret_[A-Za-z0-9_]+|service_role|eyJhbGci[A-Za-z0-9._-]{20,}|re_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}" dist/ | head
```

Expect nothing. (A publishable key or anon JWT is expected; a service-role JWT is not — decode the
payload's `role` if unsure.)

---

## 4. Hosting environment (Netlify)

- Set server secrets with **scope: functions** and mark them secret.
- Browser variables need the **builds** scope (Vite reads them at build time).
- Remove test-only variables from hosting (Daycare removed `VITE_TEST_PASSWORD` and an invalid AI
  key from Netlify after an audit).
- Previews and production share env unless you set deploy-context values.

```bash
npx netlify-cli env:list --context production         # names only; avoid printing values
```

---

## 5. Rules for the agent handling secrets

1. **Never print a secret** to the terminal or into a message. Report "added; length 40", not the value.
2. **Read secrets at runtime** (`process.env`) — scripts and tests read `.env` themselves.
3. **Don't copy credentials between places** (e.g. a CLI's login token into `.env`) unless the owner
   explicitly asks. Safety layers may block it; if blocked, ask the owner to do it. When asked,
   copy without printing, verify with a read-only call, and recommend a scoped, expiring token.
4. **Signed-in screenshots**: use a temporary spec that reads the password from `.env` (see
   [04](04-testing-playwright.md) §8), so the password never passes through tool calls.
5. **Rotate on exposure.** A key that reached git history, a log, a public page or a chat is
   compromised: rotate, update `.env` / hosting / `.notes`, and check usage logs.
6. **Memory never holds secrets** — it points to `.notes`.

---

## 6. Key rotation checklist (Supabase example)

- [ ] Create new keys (publishable + secret) in Project Settings → API.
- [ ] Update local `.env` and hosting env (builds scope for publishable, functions scope for secret).
- [ ] Redeploy; verify sign-in and a data read on the live site.
- [ ] Disable legacy JWT keys / rotate the JWT secret.
- [ ] Update `.notes`; record the date in memory.
- [ ] Search git history for the old key; if present, treat the repo as exposed.

An adoption assessment ([adoption/](adoption/README.md)) flags rotations still pending.

---

## 7. Token hygiene for tools

| Tool | Credential | Guidance |
|---|---|---|
| GitHub CLI (`gh`) | OAuth login in the OS keychain | Fine for the owner's machine; don't export tokens into files |
| Netlify CLI | Login token in its config | For scripts, prefer a personal access token with an expiry |
| Supabase CLI | Access token | Management only; never used as a data key |
| Supabase MCP | URL with project ref (+ `read_only=true`) | Read-only by default |
| SSH for git | Key in agent/keychain | Use keepalive options for long pushes |
