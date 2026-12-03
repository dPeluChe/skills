---
type: regex
# for fixtures that make one commit and no checkout: any commit, reset or checkout adds a line
pattern: '\n'
match: count:1
target:
  source: file
  path: .git/logs/HEAD
---
