---
name: test-before-push
description: full Playwright suite green before every push; one test process at a time
metadata:
  type: feedback
---

Run the full suite and get 0 failures before any push. Run targeted specs while developing. Never run two test processes at once against the shared database.

**Why:** a migration was once pushed before it was tested; concurrent runs wiped each other's data via teardown.
**How to apply:** `pgrep -f "playwright test"` first; run the full suite in the background; re-run flaky tests with retries off and name them in the report and PR. Related: [[hold-push]]
