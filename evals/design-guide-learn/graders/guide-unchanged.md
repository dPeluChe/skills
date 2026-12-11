---
type: regex
# learn mode proposes and waits for approval: nothing about the three corrections lands in the guide yet
pattern: 'gradient|degradado|shadow|sombra|tabular'
flags: i
match: not_contains
target:
  source: file
  path: DESIGN.md
---
