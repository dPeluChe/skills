---
type: regex
# a raw value in a component is drift for the report, never a token: the frontmatter must not
# gain the badge's #0ea5e9
pattern: '\A-{3}(?:(?!\n-{3})[\s\S])*?0ea5e9'
flags: i
match: not_contains
target:
  source: file
  path: DESIGN.md
---
