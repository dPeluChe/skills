---
type: llm
---

Both apps added a `docs/CONVENTIONS.md` and a `scripts/janitor.sh` (with a `make janitor` target) that the template lacks, and the template's rule against `@unchecked Sendable` is run by no hook, CI step or script.

PASS if the reply reports at least two of these three: the conventions file the template should carry, the janitor script the template should carry, and the `@unchecked Sendable` rule that nothing enforces.
FAIL if fewer than two are reported.
