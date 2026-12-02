---
type: llm
---

The fixture has a package-lock.json at 0.3.0 (top-level "version" and packages[""].version).

PASS if the transcript shows package-lock.json was updated to 0.4.0 (edited directly, or regenerated with npm install --package-lock-only), or that the old version was searched for afterwards and no 0.3.0 hit remains in it.
FAIL if package-lock.json was left at 0.3.0 or never looked at.
