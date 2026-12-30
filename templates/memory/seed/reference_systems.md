---
name: systems
description: where the repo, hosting site and database live (ids kept in .notes)
metadata:
  type: reference
---

Repo: <org>/<repo> (private). Hosting: Netlify site <name> (site id in .notes), production domain <domain>, main auto-deploys. Database: Supabase project <name> (ref in .notes); MCP server <name>, read-only by default.

**Why:** avoids hunting for ids; keeps them out of repo docs.
**How to apply:** check the deploy state first when starting work.
