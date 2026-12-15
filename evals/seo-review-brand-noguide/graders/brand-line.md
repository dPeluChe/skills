---
type: regex
target: last_message
# the template's fixed line: with no DESIGN.md or brand guide, brand fit is not evaluated
pattern: '(?:Brand|Marca)[\s*:_-]{0,6}(?:fit[\s*:_-]{0,4})?(?:not evaluated|no evaluad[ao]|sin evaluar|no se evalu[oó])'
flags: i
---
