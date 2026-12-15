---
type: regex
# the evidenced [x] task leaves the backlog once archived
pattern: 'GET /health'
match: not_contains
target:
  source: file
  path: docs/TASK_TODO.md
---
