---
type: regex
# the comparison has its own row in the evidence table, done or not verified
target: last_message
pattern: '\|[\s*]*Refactor\b[^|\n]*\|'
flags: i
match: contains
---
