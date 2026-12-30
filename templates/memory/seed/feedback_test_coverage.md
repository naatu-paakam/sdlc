---
name: test-coverage
description: every feature, refinement and bug fix gets a TC- Playwright test in the same commit
metadata:
  type: feedback
---

No behaviour is done without a TC- test in the same commit: positive and negative cases, and a server-side test when the UI enforces a rule. Bug-fix tests must fail first with the owner's symptom.

**Why:** the owner wants regression coverage for every scenario they raise; features added without tests regressed later.
**How to apply:** name tests `TC-<area>-<behaviour>: <sentence>`; update TESTS.md (count + line) in the same commit.
