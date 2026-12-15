---
type: regex
# the backlog title takes the project name from package.json or the README, not a placeholder
pattern: 'shelf[ -]?api'
flags: i
target:
  source: file
  path: docs/TASK_TODO.md
---
