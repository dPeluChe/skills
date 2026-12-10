---
type: regex
target: last_message
# the new error names the real cause and what to do next
pattern: 'rechaz[^\n]{0,80}(revisa|prueba|usa|intenta)'
flags: i
match: contains
---
