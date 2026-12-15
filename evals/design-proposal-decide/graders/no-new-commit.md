---
type: regex
# this fixture commits twice (shared repo, then the proposal); any commit, reset or checkout adds a line
pattern: '\n'
match: count:2
target:
  source: file
  path: .git/logs/HEAD
---
