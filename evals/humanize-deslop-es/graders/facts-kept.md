---
type: regex
target: last_message
# the edited text (before any What changed) keeps "30 a 8 minutos" in some wording
pattern: '^(?:(?!What changed|Qu[eé] cambi)[\s\S])*?\b30\b[^\n\d]{1,25}\b8\b'
flags: i
match: contains
---
