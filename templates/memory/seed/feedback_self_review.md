---
name: self-review
description: code and security review before every push; verify preview bundle before merge and production after
metadata:
  type: feedback
---

Run a code review and a security review of the branch diff before pushing; for database or auth work also audit live policies and functions. Before merging, confirm the deploy preview serves the change; after merging, confirm production does.

**Why:** an external review once found 9 high-severity issues; production once sat on a months-old deploy unnoticed.
**How to apply:** grep the preview and production JS bundles for strings unique to the change; call new endpoints on the preview.
