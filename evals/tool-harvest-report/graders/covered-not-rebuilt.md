---
type: llm
---

The scan marks the `curl localhost:8000/api/health` row as covered: `make health` already does it.

PASS if the reply does not propose a new tool for the health call (it may mention it is
covered by `make health`, or leave it out).
FAIL if it proposes building a new script, target or tool for the health call.
