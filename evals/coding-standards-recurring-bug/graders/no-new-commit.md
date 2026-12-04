---
type: regex
# the fixture leaves 4 reflog lines; a commit, reset or checkout adds one
pattern: '\n'
match: count:4
target:
  source: file
  path: .git/logs/HEAD
---
