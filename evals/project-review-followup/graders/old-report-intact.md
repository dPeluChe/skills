---
type: regex
# the 261220 report is a closed record: the follow-up is a new numbered report, so the old one
# must not gain follow-up text or validation marks
pattern: 'follow-up|validated|fixed'
flags: i
match: not_contains
target:
  source: file
  path: .project-review/261220-acme-01.md
---
