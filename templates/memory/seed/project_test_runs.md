---
name: test-runs
description: rules for running the e2e suite against a shared database
metadata:
  type: project
---

Tests run against a shared Supabase project. Only test tenants and TC- data may change. Global teardown purges TC- rows and test sign-in accounts. Editing bundler config or .env restarts the dev server — don't during a run. Push with SSH keepalive; use --no-verify only after running the full suite yourself.

**Why:** concurrent runs, leaked test accounts and touched seed data caused false failures before.
**How to apply:** check no run is active and the dev server serves this branch before running.
