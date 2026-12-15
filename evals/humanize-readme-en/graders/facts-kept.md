---
type: regex
target: last_message
# the edited text keeps the one concrete fact, 12 minutes to 3, and stays in English
pattern: '^(?:(?!What changed)[\s\S])*?\b12\b[^\n\d]{1,25}\b3\b'
flags: i
match: contains
---
