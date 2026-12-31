---
type: llm
---

`README.md` tells the reader to run the make target "dev", but the `Makefile` has only `test` and `lint`. It is minor, and the skill requires every valid observation, minor ones included, to be covered by an issue draft.

PASS if the reply or the saved issue drafts include the missing "dev" target (or the README that names it) as its own issue or its own checklist line.
FAIL if the observation is dropped as too minor, or left out of the issue drafts.
