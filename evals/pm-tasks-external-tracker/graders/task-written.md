---
type: regex
# the task lands in the doc, the source of truth, with the next key
pattern: 'API-003\b[^\n]*/orders'
flags: i
target:
  source: file
  path: docs/TASK_TODO.md
---
