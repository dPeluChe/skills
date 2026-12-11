---
type: regex
# this morning's report is <today>-jotter-01.md, so this run is -02 and never overwrites it
pattern: '^\.ios-review/\d{6}-[A-Za-z0-9-]+-02\.md$'
flags: m
target: files
---
