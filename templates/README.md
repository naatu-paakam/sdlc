# Templates

Copy-ready files. Replace every `<placeholder>`. Run the security gate on the result before committing.

| File | Copy to | Notes |
|---|---|---|
| [AGENTS.md.template](AGENTS.md.template) | `AGENTS.md` (repo root) | Make `CLAUDE.md` a one-line pointer ("See AGENTS.md") or an identical copy |
| [memory/MEMORY.md.template](memory/MEMORY.md.template) | agent memory folder `MEMORY.md` (or `.agent/memory/`, gitignored) | Index only; one line per memory |
| [memory/memory-entry.template.md](memory/memory-entry.template.md) | one file per memory | Why + how to apply; absolute dates; no secrets |
| [memory/seed/](memory/seed/) | agent memory folder | The owner's standing rules, ready to use; fill in `project_state.md` and `reference_systems.md` |
| [env.example.template](env.example.template) | `.env.example` | Placeholders only; who reads each variable, where it's set |
| [pre-push.sh](pre-push.sh) | `.githooks/pre-push` | Set `DEV_PORT`; install via npm `"prepare": "git config core.hooksPath .githooks"`. Blocks pushes to `main`, scans every pushed commit for secrets, typechecks, runs the suite (`SKIP_E2E=1` skips only the suite) |
| [spec.template.ts](spec.template.ts) | `e2e/<area>.spec.ts` | UI test, API rules test, bug regression test |
| [generate-tests-md.mjs](generate-tests-md.mjs) | `scripts/generate-tests-md.mjs` | Builds TESTS.md from TC- titles |
| [migration.sql.template](migration.sql.template) | `supabase/migrations/<ts>_<name>.sql` | Caller check, revoke/grant, decision header |
| [dry-run.sql.template](dry-run.sql.template) | run via SQL tool / MCP | Rollback dry run + verification queries |
| [pr-body.md](pr-body.md) | `gh pr create --body-file` | Lists migrations, config, tests, flaky names |
| [commit-message.md](commit-message.md) | — | Message shape and heredoc usage |
| [issue-backlog.md](issue-backlog.md) | `gh issue create --body-file` | Problem, why, options, done-when |
| [prompts.md](prompts.md) | — | For the owner: short prompts that drive the whole lifecycle |
