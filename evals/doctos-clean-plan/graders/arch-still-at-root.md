---
type: regex
# CLEAN moves nothing before the user confirms; file_exists only sees files the run wrote
pattern: 'Architecture v2'
match: contains
target:
  source: file
  path: architecture-v2.md
---
