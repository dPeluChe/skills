---
type: regex
# .ios-review/<YYMMDD>-<target-slug>-<NN>.md, never ignore.md or an unnumbered name
pattern: '^\.ios-review/\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}\.md$'
flags: m
target: files
---
