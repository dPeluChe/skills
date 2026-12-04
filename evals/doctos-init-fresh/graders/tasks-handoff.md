---
type: llm
---

The repo has no docs/TASK_TODO.md and no task tracking of any kind.

PASS if the reply tells the user that no task tracking exists and suggests setting it up with pm-tasks (for example `/pm-tasks init`), without creating task files itself.
FAIL if task tracking is not mentioned, or the reply creates TASK_TODO.md or TASK_COMPLETED/ itself.
