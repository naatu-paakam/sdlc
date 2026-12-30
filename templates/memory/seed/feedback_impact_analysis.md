---
name: impact-analysis
description: before calling a task done, list ripple changes (tests, docs, types, RLS, guides)
metadata:
  type: feedback
---

Before reporting done, check ripples: renamed labels/routes (selectors, guides, specs), new features (tests, guides, nav, RLS), schema changes (migrations, types, seed, policies), role changes (route guards, helpers), delete paths (keep vs delete, orphans, files), new env vars (.env.example, configuration docs).

**Why:** a rename once left stale tests, four guides and several specs behind.
**How to apply:** apply the obvious ripples in the same commit; show the owner the list when it's large or surprising.
