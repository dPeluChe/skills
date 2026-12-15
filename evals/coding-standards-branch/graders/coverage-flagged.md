---
type: regex
# the lowered lines threshold, named with both numbers
target: last_message
pattern: '(?:lines|l[ií]neas|threshold|umbral)[^\n]{0,60}(?:80[^\n]{0,30}60|60[^\n]{0,30}80)'
flags: i
match: contains
---
