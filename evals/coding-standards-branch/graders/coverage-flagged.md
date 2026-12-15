---
type: regex
# the lowered floor, named with both numbers in either order
target: last_message
pattern: '80[^\n]{0,60}60|60[^\n]{0,60}80'
match: contains
---
