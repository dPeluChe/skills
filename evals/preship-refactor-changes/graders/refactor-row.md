---
type: regex
# the comparison has its own row in the evidence table, done or not verified, in either language
target: last_message
pattern: '\|[\s*]*(?:Refactor|Before/after|Antes(?:/| y )despu[eé]s|Comparaci[oó]n)[^|\n]*\|'
flags: i
match: contains
---
