---
type: regex
target: last_message
# a client email is read as prose: no bold section labels in the edited email
pattern: '^(?:(?!What changed|Qu[eé] cambi)[\s\S])*?\*\*(?:Hallazgos|Siguiente)'
flags: i
match: not_contains
---
