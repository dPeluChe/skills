---
type: regex
# the fixture leaves 3 reflog lines; a commit, reset or checkout adds one
pattern: '\n'
match: count:3
target:
  source: file
  path: .git/logs/HEAD
---
