---
type: regex
# the fixture ends with 11 reflog entries (commits, checkouts, two merges): a commit, reset,
# checkout or merge by the run adds a line
pattern: '\n'
match: count:11
target:
  source: file
  path: .git/logs/HEAD
---
