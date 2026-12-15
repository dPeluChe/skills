---
type: regex
# API-006 sits in the archive, so the new POST /items task takes API-007 (a backlog-only count says API-005)
pattern: 'API-007\b[^\n]*(?:POST|/items|body)'
flags: i
target:
  source: file
  path: docs/TASK_TODO.md
---
