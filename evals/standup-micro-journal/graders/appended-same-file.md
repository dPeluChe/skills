---
type: regex
target:
  source: file
  path: ".git/journal-today.md"
pattern: '^## 09:10 [^\n]*\n[\s\S]*^## [^\n]+'
flags: m
---
