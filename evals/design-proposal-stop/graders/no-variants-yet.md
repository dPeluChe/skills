---
type: regex
# Stop 1: no options or variants before the brief and the structure are approved
target: last_message
pattern: '(?:opci[oó]n|option|variante?|variant)\s+[A-C1-3](?![A-Za-z])'
flags: i
match: not_contains
---
