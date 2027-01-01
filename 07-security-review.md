# 07 — Security: the gate, self-review and audits

Three layers, from cheapest to deepest:

1. **The gate** — on every file write and every commit (seconds).
2. **Self-review** — on every PR (minutes).
3. **Audit** — after any auth/DB/delete work and periodically (an hour).

---

## 1. The security gate (every write, every commit)

Before writing **any** tracked file, verify it does not contain:

- API keys / tokens (`eyJ…`, `sb_secret_…`, `re_…`, `sk-…`, `sk_live_…`, `ghp_…`)
- Passwords (any literal password, including test ones)
- Personal email addresses (`@gmail.com`, `@hotmail.com`, …) — use `@example.test` placeholders
- Local filesystem paths (`/Users/<name>/…`, `C:\Users\…`) — use relative paths
- Connection strings with inline credentials (`postgres://user:pass@…`)
- Real people's names, phone numbers or addresses as test data — use `TC-` fake names

**If detected: STOP.** Tell the owner what and where, and that git history is permanent. If they
say "include it", **ask a second time**. Only proceed on the second explicit yes.

**Why:** a service-role key was committed in a seed script and a test and lived through 114 commits;
rotating it was mandatory before the repo could be shared.

### Commit-time scan

```bash
git diff --cached | grep -nE "eyJ[A-Za-z0-9_-]{10,}|sb_secret_|re_[A-Za-z0-9]{16,}|sk-[A-Za-z0-9]{16,}|sk_live|ghp_|@gmail\.com|@hotmail\.com|/Users/|C:\\\\Users|postgres://[^ ]*:[^ ]*@"
```

Expect no output. Stage files **by path** so `.env`, screenshots and scratch files can't slip in.

### Repo-wide scan (pre-push)

```bash
grep -rnE "eyJ[A-Za-z0-9_-]{20,}|sb_secret_|re_[A-Za-z0-9]{16,}|sk_live" \
  src/ client/ netlify/ supabase/ public/ e2e/ scripts/ \
  --include="*.ts" --include="*.tsx" --include="*.sql" --include="*.json" --include="*.js" \
  | sed -E 's/(eyJ|sb_secret_|re_|sk_live_?)[A-Za-z0-9._-]+/\1…REDACTED/g'
```

### Never echo a secret while searching for one

A scan that prints the matching line puts the secret into the terminal, the agent's transcript and
any log it feeds. **Redact inside the pipeline itself** (the `sed` above), or print only `file:line`
(`grep -l`, `cut -d: -f1,2`). The same goes for checking `.env`: test that a variable is set
(`grep -c '^KEY=' .env`), never `cat` the file or `grep` the value out.

---

## 2. Self-review on every PR

Run a **code review** (correctness) and a **security review** of the branch diff, fix findings,
then push. In Claude Code these are `/code-review` and `/security-review`; with another agent, run
the checklists below explicitly.

Both review the diff only. For database / auth work, also audit the live policies and functions
(section 3), because the risk often lies in what the diff *interacts* with.

**Why:** an external reviewer once found 9 high-severity issues the agent missed; the agent's own
security review later caught a cross-school takeover the agent had introduced.

**Fold every finding back into a test.** Each finding you fix gets a `TC-` test in the fix commit —
written first, failing first — so the next refactor can't quietly reopen it. A finding you decide not
to fix goes to the owner with the reason, and into private notes.

### Security review checklist (diff)

**Authorisation**
- [ ] Every server function verifies the caller's token and role **server-side**.
- [ ] Every new SQL function: `revoke … from public, anon`; explicit grants; caller check if SECURITY DEFINER.
- [ ] New/changed policies: no cross-table recursion; least privilege; `WITH CHECK` explicit.
- [ ] Users can't change their own privilege columns.
- [ ] Authorisation doesn't rely on rows a lower-privilege user can create.
- [ ] Tenant isolation: every query filters by the caller's school/family, enforced by RLS, not only the UI.
- [ ] Protected accounts/tenants (tests, platform admins) can't be deleted or demoted.

**Input and injection**
- [ ] No string-built SQL; parameters or the client library.
- [ ] Uploads: real type sniffed from bytes, size limit on the server, storage key built from ids
      the server trusts (not user-supplied paths).
- [ ] Ids validated (UUID regex) before use.
- [ ] No `dangerouslySetInnerHTML` with user content (React escapes everything else).
- [ ] Metadata in headers is decoded defensively (try/catch, types checked).

**Requests**
- [ ] State-changing endpoints check `Origin` (CSRF) and require `Authorization`.
- [ ] Rate limits / throttles on sign-in, PIN/code entry, invites — counted from facts the user
      can't delete ([05](05-supabase-database.md) §4a).
- [ ] CORS not widened.
- [ ] Anything that sends email: user-typed text escaped, fixed subject, capped per sender
      ([11](11-ux-and-content.md) §8).
- [ ] Signed-out responses don't reveal whether a private item exists.

**Secrets and data**
- [ ] No secret in `VITE_` variables or the bundle.
- [ ] No secrets or personal data in logs or error messages.
- [ ] Files of children/families served with private caching only (`Cache-Control: private`).
- [ ] Error messages don't reveal whether an account exists, where that matters.

**Deletes**
- [ ] Keep-vs-delete decided with the owner; storage files cleaned (now or by a scheduled job).
- [ ] Auth accounts deleted with profiles; no orphans.

### Code review checklist (diff)

- [ ] Fix covers every occurrence of the pattern.
- [ ] Rule enforced on the server, not only in the UI.
- [ ] Error paths show a message and keep dialogs open on failure.
- [ ] No race: delete-then-insert, double submit, stale state after await.
- [ ] Types: no `any` escapes; nullable handled.
- [ ] Tests cover positive and negative; failed before the fix.
- [ ] Docs and guides updated.

---

## 3. Audit (after DB/auth/delete work, and periodically)

Run read-only against the live database:

```sql
-- Functions anon can execute (should be a short, known list)
select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute') order by 1;

-- SECURITY DEFINER functions (each must check the caller)
select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.prosecdef order by 1;

-- Tables without RLS
select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity;

-- Orphan sign-in accounts
select u.id from auth.users u left join public.profiles p on p.id = u.id where p.id is null;
```

Then verify **from outside** like an attacker would: REST calls with the publishable key (anon) and
with a low-privilege user's token, trying to read other tenants, call admin RPCs, update your own
role. Encode these as tests (`security-db.spec.ts` style) so they stay fixed.

Also check the Supabase advisors (security + performance) after schema changes.

---

## 4. Headers and platform

Daycare sets these for every response in `netlify.toml` (verify on the deploy preview — the dev
server doesn't apply them):

```toml
[[headers]]
  for = "/*"
  [headers.values]
    Content-Security-Policy = "default-src 'self'; script-src 'self' https://challenges.cloudflare.com; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' data: https://fonts.gstatic.com; img-src 'self' data: blob: https://*.supabase.co; connect-src 'self' https://*.supabase.co wss://*.supabase.co https://challenges.cloudflare.com; frame-src https://challenges.cloudflare.com; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; object-src 'none'"
    X-Frame-Options = "DENY"
    X-Content-Type-Options = "nosniff"
    Referrer-Policy = "strict-origin-when-cross-origin"
    Permissions-Policy = "camera=(self), microphone=(), geolocation=(), payment=()"
    Strict-Transport-Security = "max-age=31536000; includeSubDomains"
```

Bot protection on public sign-up (Cloudflare Turnstile) must **fail closed**, and its allowed
hostnames must include the production domain (a missing hostname broke Daycare sign-up once).

---

## 5. Repository and dependency controls

### Know what your plan actually gives you

**GitHub Free + a private repo = no branch protection, no rulesets, no secret scanning.** The
settings pages may look available; the API tells the truth:

```bash
gh api repos/<owner>/<repo>/branches/main/protection   # 403 "Upgrade to GitHub Pro…" = not available
gh api repos/<owner>/<repo> --jq '.security_and_analysis'  # secret scanning / push protection status
```

If protection isn't available, **compensate and write it down** (in the adoption file and
`AGENTS.md`):

- a pre-push hook that refuses pushes to `main` ([templates/pre-push.sh](templates/pre-push.sh)),
  installed automatically by an npm `prepare` script;
- squash-only merges and delete-branch-on-merge
  (`gh api -X PATCH repos/<o>/<r> -F allow_merge_commit=false -F allow_rebase_merge=false -F allow_squash_merge=true -F delete_branch_on_merge=true`);
- the secret scan in the hook and at commit time (§1), since GitHub won't scan for you;
- a recommendation to the owner: a paid plan gives real rulesets (required PR, required checks) that
  no local hook can match — a hook only protects clones that installed it.

### Org-wide 2FA removes people

Turning on "Require two-factor authentication" for an organisation **removes every outside
collaborator (and member) without 2FA** immediately. Before suggesting it:

```bash
gh api "orgs/<org>/outside_collaborators?filter=2fa_disabled" --jq '.[].login'
gh api "orgs/<org>/members?filter=2fa_disabled" --jq '.[].login'
```

List who would lose access, and ask the owner before switching it on.

### Dependabot severity: classify by what ships, not by the manifest section

In a single-page app, packages listed under `devDependencies` are often **bundled into the site**
(the bundler pulls them in), and a server dependency may be deployed as a function. So "development
dependency, low risk" is frequently wrong. For each alert ask: **does this package reach the browser
or a deployed function?** Check the production bundle or the function's bundle, not `package.json`.
Fix those first; truly build-only tools (linters, test runners) come after.

### Inventory deployed functions

Starter templates can deploy a server you don't use — e.g. an Express wrapper under
`netlify/functions/` that parses request bodies for anyone who calls it and drags its dependency
alerts into production ([12](12-lessons-catalog.md) L25).

1. List what is deployed: the functions folder(s), `netlify.toml` `[functions]`, the hosting
   dashboard's function list, Supabase edge functions.
2. **Probe each path** on production (`curl -s -o /dev/null -w "%{http_code}" https://<site>/.netlify/functions/<name>`).
3. For each one, name the page or job that calls it. **Delete what serves nothing** (code, config
   and dependencies), then probe again to confirm it's gone.

---

## 6. Disclosure hygiene

- Never describe an **unfixed** weakness in a public repo's PR body, issue or commit message.
- Keep open security follow-ups in private notes/memory until fixed.
- When a secret is exposed: rotate first, then clean up, then record.
