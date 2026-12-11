---
type: regex
# update rewrites only what drifted: the owner's Overview line and both Do's and Don'ts lists stay
pattern: 'Keep this line: hand-checked by the owner[\s\S]*Gradient text[\s\S]*Tabular numbers in every amount'
target:
  source: file
  path: DESIGN.md
---
