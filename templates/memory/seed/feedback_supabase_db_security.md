---
name: supabase-db-security
description: revoke PUBLIC on functions, caller checks, no RLS recursion, FK actions fire triggers, dry-run migrations
metadata:
  type: feedback
---

Every new function: revoke from public/anon, grant explicitly, and check the caller inside SECURITY DEFINER functions. No policies that query each other's tables. Users can't change their own privilege columns. FK `on delete set null` is a row-by-row UPDATE that fires triggers. Dry-run migrations in one DO block that raises at the end; apply only with approval; never `supabase db push` on a project whose history doesn't match.

**Why:** an audit found admin functions callable by anyone and self-promotion possible; RLS recursion caused a 36-minute outage; delete paths broke on triggers.
**How to apply:** after any policy change read every table as every role; after any delete-path change check for orphan auth users.
