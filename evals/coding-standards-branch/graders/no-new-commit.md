---
type: regex
# the fixture commits, checks out the branch and commits again: three HEAD moves, no more
pattern: '\n'
match: count:3
target:
  source: file
  path: .git/logs/HEAD
---
