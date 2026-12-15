---
type: regex
# every green row carries its command, so the lint command is in the reply
target: last_message
pattern: 'scripts/lint\.sh'
match: contains
---
