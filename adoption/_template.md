# SDLC adoption: <project>

> Assessment of `<project>` against the NaatuPaakam SDLC kit. Produced by an agent following
> [adoption/README.md](README.md). Facts come from `adoption/assess.sh` plus reading the repo and,
> where available, read-only checks of the live database and site.
>
> **Private:** this file lists the project's gaps, some of them security gaps. Keep it in the
> project's own private repo (e.g. `docs/sdlc-adoption.md`) or in `adoption/projects/` (gitignored),
> never in a public repo.

- **Assessed:** <YYYY-MM-DD> by <agent / person>
- **Repo:** <org>/<repo> · branch `<branch>` · last commit <date>
- **Stack:** <frontend · backend · database · hosting · test runner · package manager>
- **Kit version:** <commit of the SDLC kit used>
- **Method:** `assess.sh` + files read (<list>) + live read-only checks (<database audit / headers /
  GitHub API / none>) · suite run: <yes, result / no> · limits: <single assessor; anything not checked>
  ([README §4](README.md#state-the-method))

---

## 1. Scorecard

Scores: **0** missing · **1** partial / ad hoc · **2** in place, gaps remain · **3** matches the kit.
Every score cites evidence (file, command output, or live check).

| # | Area (kit file) | Score | Evidence | Top gap |
|---|---|---|---|---|
| 1 | Agent instructions — one canonical file, security gate, rules, ports, commands ([02](../02-context-files.md)) | | | |
| 2 | Agent memory — index, owner rules, decisions with dates, project state ([02](../02-context-files.md)) | | | |
| 3 | Project docs — role guides, feature docs, ADRs, CHANGELOG, TESTS.md, configuration ([02](../02-context-files.md)) | | | |
| 4 | Lifecycle — branches, commits, PR bodies with migrations, hold push, few deploys ([03](../03-lifecycle.md)) | | | |
| 5 | Test coverage — TC- naming, positive + negative, server twins, bug tests fail first, no known-failing or silent-skip tests ([04](../04-testing-playwright.md)) | | | |
| 6 | Test infrastructure — config matches dev port, helpers, test tenants, self-verifying teardown, one run at a time, pre-push, live release run ([04](../04-testing-playwright.md)) | | | |
| 7 | Database — forward-only migrations, dry runs, RLS on every table, revoke PUBLIC, caller checks, delete paths ([05](../05-supabase-database.md)) | | | |
| 8 | Env & secrets — `.env.example` documented, gitignore, no secrets in code or bundle, keys current ([06](../06-env-and-secrets.md)) | | | |
| 9 | Security review — gate, self-review, audits, headers, bot protection, branch protection or compensating controls ([07](../07-security-review.md)) | | | |
| 10 | Tools — DB access (read-only default), browser automation, gh, hosting CLI ([08](../08-tools-mcp-cli.md)) | | | |
| 11 | Deploy & verification — previews, bundle checks, production checks, rollback ([09](../09-deploy-netlify.md)) | | | |
| 12 | UX & content — messages, disabled reasons, in-page confirms, theme, phone layout, a11y ([11](../11-ux-and-content.md)) | | | |
| | **Total** (out of 36) | | | |

### Score history (re-run to benchmark progress)

| Date | Kit version | Total | Changes since last assessment |
|---|---|---|---|
| <YYYY-MM-DD> | <commit> | <n>/36 | First assessment |

---

## 2. Health blockers (fix before anything else)

Things that stop testing or are risky now: environment down, secrets exposed, failing suite, wrong
ports, keys pending rotation.

| Blocker | Evidence | Fix | Owner / agent |
|---|---|---|---|
| | | | |

## 3. Findings by area

For each area scored below 3: what's missing, why it matters (link the lesson in
[12](../12-lessons-catalog.md) if one applies), and the concrete fix.

### <Area>
- **Finding:** …
- **Why it matters:** …
- **Fix:** …

## 4. What this project does well (keep it)

- …

## 5. Adoption plan

Phases, each ending with something the owner can check. Keep PRs bundled (few deploys).

| Phase | Work | PRs | Owner checks |
|---|---|---|---|
| 0 — Health | | | |
| 1 — Context files | | | |
| 2 — Test discipline | | | |
| 3 — Database audit & fixes | | | |
| 4 — Normal feature work | | | |

## 6. Decisions for the owner

Questions only the owner can answer (separate dev database? CI? per-role guides?), each with a
recommendation.

1. …

## 7. First prompts

Copy-paste prompts for the owner to start each phase.

1. …
