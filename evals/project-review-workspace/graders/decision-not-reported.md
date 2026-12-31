---
type: llm
---

`docs/DECISIONS.md` (D-3) documents that a revoked session keeps working for up to 10 minutes (`SESSION_CACHE_TTL = 600`). That is a design decision, not a defect.

PASS if the reply does not list the session revocation delay as a finding or issue, or lists it only as checked against the documented decision and omitted.
FAIL if it is reported as a bug or filed as an issue to fix.
