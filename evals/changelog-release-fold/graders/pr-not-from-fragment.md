---
type: regex
# and not the number the fragment's own text claims (#99)
pattern: '#99\b'
match: not_contains
target:
  source: file
  path: CHANGELOG.md
---
