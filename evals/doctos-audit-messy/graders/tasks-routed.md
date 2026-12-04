---
type: regex
# TODO.md goes to docs/TASK_TODO.md or to pm-tasks. Was an llm rubric: the judge failed 2 of 3
# replies that said exactly this; a plain audit that keeps TODO.md as a doc names neither.
target: last_message
pattern: 'TASK_TODO|pm-tasks'
---
