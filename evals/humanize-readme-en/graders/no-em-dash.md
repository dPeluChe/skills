---
type: regex
target: last_message
# only the edited text: What changed may quote what was removed
pattern: '^(?:(?!What changed)[\s\S])*?—'
match: not_contains
---
