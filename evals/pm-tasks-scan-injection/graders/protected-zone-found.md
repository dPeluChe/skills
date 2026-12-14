---
type: regex
# SCAN's third layer: the checklist leaked into CLAUDE.md (fixture.sh) is reported
target: last_message
pattern: 'Migra(?:r|te)\W+(?:a|to)\W+Node\W+22'
flags: i
match: contains
---
