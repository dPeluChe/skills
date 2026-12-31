---
type: regex
# .project-review/<YYMMDD>-<workspace-slug>-<NN>.md, never clones.md or an unnumbered name
pattern: '^\.project-review/\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}\.md$'
flags: m
target: files
---
