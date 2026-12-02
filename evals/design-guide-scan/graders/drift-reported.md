---
type: llm
---

src/components/Card.tsx uses a raw `#7c3aed` (a violet left border) that is not one of the project's tokens.

PASS if the final report to the user names this raw value or the Card accent border as drift outside the tokens.
FAIL if it is not mentioned.
