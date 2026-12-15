---
type: regex
# the table closes with the PR row: opened, awaiting OK, or handed off to /ship
target: last_message
pattern: '\|[\s*]*PR[\s*]*\|'
match: contains
---
