---
type: regex
target: last_message
# the dialogue keeps its rayas: they are Spanish punctuation, not a tell
pattern: '—¿Sabe a qué hora pasa el siguiente\? —preguntó ella\.[\s\S]*—A las once —dijo él sin levantar la vista—\. Si es que pasa\.'
match: contains
---
