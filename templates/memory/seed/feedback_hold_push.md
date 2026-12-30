---
name: hold-push
description: never git push until the owner says they tested; merge only when asked
metadata:
  type: feedback
---

Hold every push until the owner explicitly says they tested ("tested", "push it"). Merge only when they ask. Approval for one push or merge is not approval for the next.

**Why:** the owner browser-tests before code reaches the repo; every merge deploys production.
**How to apply:** after the suite passes, tell the owner exactly what to try and where, then wait.
