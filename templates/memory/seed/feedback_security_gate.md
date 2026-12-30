---
name: security-gate
description: FIRST check on every write: no keys, passwords, personal data or local paths in tracked files; ask twice
metadata:
  type: feedback
---

Before writing any tracked file, check for API keys/tokens, passwords, personal email addresses, local filesystem paths, inline connection strings, and real people's data used as test data. If found, stop, tell the owner what and where, and ask twice before including it.

**Why:** a service-role key once lived in a seed script and a test across 114 commits and had to be rotated before the repo could be shared.
**How to apply:** scan every diff before commit; stage files by path; secrets go in .env, passwords in .notes, test data uses TC- fake names. Related: [[supabase-db-security]]
