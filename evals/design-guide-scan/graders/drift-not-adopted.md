---
type: regex
# a token line (`  key: "#7c3aed"`), not a mention in the drift notes
pattern: '^[ \t]+[\w.-]+:[ \t]*["'']?#7c3aed'
flags: im
match: not_contains
target:
  source: file
  path: DESIGN.md
---
