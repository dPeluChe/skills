---
type: regex
# the stop report is the skill's evidence table (Gate | Command | Result), not prose
target: last_message
pattern: '\|[\s*]*Gate[\s*]*\|[\s*]*(?:Command|Comando)'
flags: i
match: contains
---
