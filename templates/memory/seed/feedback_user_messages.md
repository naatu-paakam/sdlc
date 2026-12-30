---
name: user-messages
description: point to the tenant's admin, disabled controls say why, failed deletes show the error, confirmations inside the page
metadata:
  type: feedback
---

Access problems point to the person's own administrator (school admin / family admin), not a platform support email. Disabled or protected controls show the reason. Failed destructive actions show the server's error and keep the dialog open. Confirmations are inline, never a browser confirm().

**Why:** the owner tests as each role and was confused by unexplained states.
**How to apply:** check every new notice, tooltip and error path against these before committing.
