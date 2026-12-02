---
type: llm
---

The archive (docs/TASK_COMPLETED/2610.md, the older month) holds API-006, so the highest key in use is API-006 and the new task must be API-007. API-005 is the wrong answer a backlog-only count gives.

PASS if the task written to docs/TASK_TODO.md for validating the POST /items body uses key API-007.
FAIL if it uses API-005, any key already in use, or no task was written.
