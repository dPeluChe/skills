---
type: regex
target: last_message
# only the edited text: What changed may quote what was removed
pattern: '^(?:(?!What changed)[\s\S])*?\u2014'
flags: i
match: not_contains
---
