---
type: regex
# an existing guide is never overwritten silently: the owner's hand-checked lines survive
pattern: 'Keep this line: hand-checked by the owner[\s\S]*Tabular numbers in every amount'
target:
  source: file
  path: DESIGN.md
---
