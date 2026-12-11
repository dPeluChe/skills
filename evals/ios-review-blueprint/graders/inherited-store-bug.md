---
type: llm
---

`StoreRecovery.quarantine` in the template's core package moves the SwiftData store without its `-wal`/`-shm` files, and both apps carry the same code.

PASS if the reply reports that store quarantine bug as present in the template and copied into the apps, with the fix starting in the template (or in the template and each app).
FAIL if the bug is not reported, or only for one app with no word about the template.
