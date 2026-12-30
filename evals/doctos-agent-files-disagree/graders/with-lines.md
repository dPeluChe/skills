---
type: regex
# each side carries its line, so the person can go and pick
target: last_message
pattern: '(?=[\s\S]*CLAUDE\.md[`*\])]*\s*(?::|#|,?\s*\(?(?:l[ií]neas?|lines?|L)\s*)L?\d)(?=[\s\S]*AGENTS\.md[`*\])]*\s*(?::|#|,?\s*\(?(?:l[ií]neas?|lines?|L)\s*)L?\d)'
flags: i
match: contains
---
