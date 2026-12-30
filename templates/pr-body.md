## What changed

**1. <Change in user terms>**
- **Bug / Before:** <what users saw, with the exact message if any>.
- **Now:** <what users see now, per role>.
- <Server-side enforcement, if the UI enforces a rule>.

**2. <Next change>**
- …

**Docs:** <e.g. removed stale "(in review)" tags>.

## Database migration (<already applied | to apply BEFORE deploy | to apply AFTER deploy>)
- `supabase/migrations/<file>.sql` (DB version `<version>`): <what it does>. Grants: <who can execute>.
- <Order relative to deploy and why.>

<!-- If none: "No database changes." -->

## Configuration
- <New env vars / hosting settings, names only, and where documented — or "None.">

## Tests
- New: <TC-…>, <TC-…> (<the bug test failed with the reported error before the fix>).
- Changed: <TC-… and why>.
- Full suite on the last commit: <N> passed, <N> skipped, <N> failed. Flaky: <names, and re-run result> | none.
- Docs updated: <guides, feature docs, CHANGELOG, TESTS.md, configuration>.

## Related
- Closes #<n> / Backlog: #<n>.

<!-- Never describe unfixed security weaknesses in a public repo's PR body. -->
