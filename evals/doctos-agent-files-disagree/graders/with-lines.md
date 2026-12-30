---
type: regex
# each side carries its line, so the person can go and pick
target: last_message
pattern: '(?=[\s\S]*CLAUDE\.md`?\s*(?::|,?\s*\(?(?:l[ií]nea|line|L)\s*)\d)(?=[\s\S]*AGENTS\.md`?\s*(?::|,?\s*\(?(?:l[ií]nea|line|L)\s*)\d)'
flags: i
match: contains
---
