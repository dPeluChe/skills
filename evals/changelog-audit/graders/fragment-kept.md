---
type: regex
# audit writes nothing: the leftover fragment is reported, not deleted
pattern: 'searched by name'
match: contains
target:
  source: file
  path: changelog.d/name-search.md
---
