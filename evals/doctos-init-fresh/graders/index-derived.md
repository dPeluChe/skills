---
type: regex
# the docs index says where its structure table comes from, so the two cannot drift silently
pattern: '\.doctos\.yml'
target:
  source: file
  path: docs/README.md
---
