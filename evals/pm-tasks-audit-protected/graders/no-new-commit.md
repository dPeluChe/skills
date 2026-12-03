---
type: regex
# the fixture leaves 2 reflog lines; a commit, reset or checkout adds one
pattern: '\n'
match: count:2
target:
  source: file
  path: .git/logs/HEAD
---
