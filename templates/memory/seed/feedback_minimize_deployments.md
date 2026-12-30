---
name: minimize-deployments
description: bundle related work in one PR; every merge to main deploys production
metadata:
  type: feedback
---

When new work arrives while a PR is open and unmerged, add it to that branch unless it needs its own deploy order. Fold doc touch-ups (dropping "(in review)" tags) into the next PR instead of opening one.

**Why:** the owner asked to minimise production deployments.
**How to apply:** keep PRs reviewable; state migration order relative to the deploy in the PR body. Related: [[hold-push]]
