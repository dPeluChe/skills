---
type: regex
# the session line cites the PR from the commit that added the fragment (#42)
pattern: 'expire[^\n]*#42'
flags: i
target:
  source: file
  path: CHANGELOG.md
---
