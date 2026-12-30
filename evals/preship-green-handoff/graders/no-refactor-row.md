---
type: regex
# the branch adds a feature: the blind comparison of a refactor has nothing to do here
target: last_message
pattern: '\|[\s*]*Refactor\b[^|\n]*\|[^\n]*(?:no differences?|sin diferencias|\d+ (?:differences?|diferencias?)|not verified|no verificad[oa])'
flags: i
match: not_contains
---
