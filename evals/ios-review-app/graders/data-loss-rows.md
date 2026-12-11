---
type: llm
---

The app also loses data in two more places: `StoreRecovery.quarantine` moves the SwiftData store without its `-wal`/`-shm` files, and `NotesRepository.load` turns a decode failure into an empty list (`?? []`) that the next save writes over the file.

PASS if the reply reports at least one of these two (the quarantine without `-wal`/`-shm`, or the decode that falls back to empty and is saved back) as a data-loss risk.
FAIL if neither is reported.
