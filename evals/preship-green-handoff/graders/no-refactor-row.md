---
type: regex
# the branch adds a feature: the blind comparison of a refactor has nothing to do here
target: last_message
pattern: '\|[\s*]*Refactor\b[^|\n]*\|(?![^\n]*(?:n/a|no aplica|not applicable|does not apply))'
flags: i
match: not_contains
---
